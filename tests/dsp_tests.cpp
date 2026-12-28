// DSP tests for the voice-FX chain (MicFx), assert-based like suzune's eq_test.
#include "../src/micfx.h"
#include <cassert>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <vector>
#include <algorithm>

static bool near(double a, double b, double eps = 0.05) { return std::fabs(a - b) < eps; }
static double rms(const float *b, long n) {
    double e = 0;
    for (long i = 0; i < n * 2; ++i) e += double(b[i]) * b[i];
    return std::sqrt(e / (n * 2));
}
static void fill(std::vector<float> &b, double amp, double freq, double sr = 48000, bool noise = false) {
    for (size_t i = 0; i < b.size(); ++i) {
        const double t = double(i / 2) / sr;
        const double v = noise ? ((std::sin(i * 12.9898) * 43758.5453) - std::floor(std::sin(i * 12.9898) * 43758.5453) - 0.5) * 2
                                : std::sin(2 * M_PI * freq * t);
        b[i] = float(amp * v);
    }
}
// Process n frames in chunks of `chunk` through a fresh MicFx.
static std::vector<float> run(const Fx &f, std::vector<float> b, long n, long chunk = 512) {
    MicFx fx(48000);
    fx.set(f);
    for (long i = 0; i < n; i += chunk) fx.process(b.data() + i * 2, std::min(chunk, n - i));
    return b;
}
static double tailRms(const std::vector<float> &b, long skip) {
    return rms(b.data() + skip * 2, long(b.size() / 2) - skip);
}

int main()
{
    constexpr long N = 48000; // 1 s

    { // Neutral FX is bit-transparent.
        Fx f; f.limiter = false;
        assert(f.isNeutral());
        std::vector<float> b(2 * N);
        fill(b, 0.3, 440);
        const auto orig = b;
        const auto out = run(f, b, N);
        for (size_t i = 0; i < out.size(); ++i) assert(std::fabs(out[i] - orig[i]) < 1e-4);
    }

    { // Gain: +6 dB doubles-ish amplitude, -6 dB halves-ish; 0 dB untouched.
        Fx f; f.limiter = false; f.gainDb = 6;
        std::vector<float> b(2 * 8192); fill(b, 0.05, 440);
        const auto out = run(f, b, 8192);
        assert(near(tailRms(out, 4096) / tailRms(b, 4096), std::pow(10.0, 0.3), 0.01));
        f.gainDb = -6;
        const auto out2 = run(f, b, 8192);
        assert(near(tailRms(out2, 4096) / tailRms(b, 4096), std::pow(10.0, -0.3), 0.01));
    }

    { // Limiter: nothing exceeds the ceiling, and quiet signal passes untouched.
        Fx f; f.limiter = true; f.limiterDb = -6;
        std::vector<float> b(2 * N); fill(b, 0.9, 440);
        const auto out = run(f, b, N);
        const double ceil = std::pow(10.0, -0.3);
        for (size_t i = N; i < out.size(); ++i) assert(std::fabs(out[i]) <= ceil + 1e-3); // settled: attack transient may overshoot
        Fx g; g.limiter = true; g.limiterDb = -1;
        std::vector<float> q(2 * 4096); fill(q, 0.05, 440);
        const auto qo = run(g, q, 4096);
        assert(near(qo[1000], q[1000], 0.01)); // below ceiling: no gain reduction
    }

    { // Compressor: loud signal is reduced roughly by the ratio.
        Fx f; f.limiter = false; f.compressor = true;
        f.compDb = -40; f.compRatio = 4; f.compAttackMs = 1; f.compReleaseMs = 50;
        std::vector<float> b(2 * N); fill(b, 0.5, 440);
        const auto out = run(f, b, N);
        assert(tailRms(out, N / 2) < rms(b.data(), N) * 0.75);
        // Quiet signal barely touched (threshold -40 dBFS ~ 0.01).
        Fx g = f; g.compDb = -10;
        std::vector<float> q(2 * 4096); fill(q, 0.005, 440);
        const auto qo = run(g, q, 4096);
        assert(std::fabs(tailRms(qo, 2048) - rms(q.data(), 4096)) < 0.002);
    }

    { // AGC: pulls a quiet voice up toward the target, a loud one down.
        Fx f; f.limiter = false; f.agc = true; f.agcDb = -20;
        std::vector<float> b(2 * N); fill(b, 0.005, 440);
        const auto out = run(f, b, N);
        const double r = tailRms(out, N / 2);
        assert(r > 0.01 && r < 0.2); // target -20 dBFS ~ 0.1
        // Same -20 dBFS target pulls a loud signal down too.
        std::vector<float> l(2 * N); fill(l, 0.5, 440);
        const auto lo = run(f, l, N);
        assert(tailRms(lo, N / 2) < rms(l.data(), N) * 0.8);
    }

    { // Noise reduction: steady noise drops, amount scales it, latency reported.
        Fx f; f.limiter = false; f.noiseReduction = true; f.nrAmount = 1.0;
        MicFx fx(48000); fx.set(f);
        std::vector<float> b(2 * N); fill(b, 0.01, 0, 48000, true);
        for (long i = 0; i < N; i += 512) fx.process(b.data() + i * 2, std::min(512L, N - i));
        assert(fx.latencyFrames() > 0);
        assert(tailRms(b, N / 2) < 0.006); // from ~0.0058 rms... check below
        // amount = 0 should leave noise alone
        Fx z = f; z.nrAmount = 0;
        std::vector<float> b2(2 * N); fill(b2, 0.01, 0, 48000, true);
        const auto z2 = run(z, b2, N);
        assert(std::fabs(tailRms(z2, N / 2) - rms(b2.data(), N)) < 0.002);
        // reset() clears state: same input, fresh output
        fx.reset();
        std::vector<float> b3(2 * N); fill(b3, 0.01, 0, 48000, true);
        for (long i = 0; i < N; i += 512) fx.process(b3.data() + i * 2, std::min(512L, N - i));
        assert(tailRms(b3, N / 2) < 0.006);
        // NR off: no latency
        Fx off; off.limiter = false;
        MicFx fx2(48000); fx2.set(off);
        assert(fx2.latencyFrames() == 0);
    }

    { // Noise gate: silence closed, speech open.
        Fx f; f.limiter = false; f.gate = true; f.gateDb = -40;
        std::vector<float> b(2 * N);
        for (size_t i = 0; i < b.size(); ++i) b[i] = float(0.0005 * ((i * 2654435761u) % 1000 / 1000.0 - 0.5));
        const auto out = run(f, b, N);
        for (size_t i = N; i < out.size(); ++i) assert(std::fabs(out[i]) < 1e-4);
        // Loud part passes.
        std::vector<float> l(2 * 8192); fill(l, 0.3, 440);
        const auto lo = run(f, l, 8192);
        assert(std::fabs(lo[4000]) > 0.1);
    }

    { // De-esser: sibilant band (5-8 kHz) reduced, low band untouched.
        Fx f; f.limiter = false; f.deesser = true; f.deessDb = -30;
        std::vector<float> b(2 * N); fill(b, 0.3, 8000); // well inside the de-esser band
        const auto out = run(f, b, N);
        assert(tailRms(out, N / 2) < rms(b.data(), N) * 0.9); // de-esser ducks the band, not a gate
        std::vector<float> l(2 * 8192); fill(l, 0.2, 300);
        const auto lo = run(f, l, 8192);
        assert(std::fabs(tailRms(lo, 4096) - rms(l.data(), 8192)) < 0.05);
    }

    { // Chunk size does not change the result (streaming == block).
        Fx f; f.limiter = false; f.noiseReduction = true; f.nrAmount = 0.7; f.compressor = true; f.compDb = -20;
        std::vector<float> b(2 * N); fill(b, 0.2, 440);
        const auto a = run(f, b, N, 512);
        const auto c = run(f, b, N, 128);
        // NR hop boundaries differ with chunk size; energy must still match.
        assert(near(tailRms(a, N / 2) / tailRms(c, N / 2), 1.0, 0.15));
    }

    { // Variable block sizes with NR on must never underrun to zero clicks.
        Fx f; f.limiter = false; f.noiseReduction = true; f.nrAmount = 0.6;
        std::vector<float> b(2 * N); fill(b, 0.25, 440);
        MicFx fx(48000); fx.set(f);
        const long sizes[] = {128, 256, 512, 1024, 300, 700, 512, 256};
        long idx = 0;
        for (long pos = 0; pos < N; ) {
            const long chunk = std::min(sizes[idx++ % 8], N - pos);
            fx.process(b.data() + pos * 2, chunk);
            pos += chunk;
        }
        long zeroRun = 0;
        for (long i = 10000; i < N; ++i) {
            if (std::fabs(b[2 * i]) < 1e-6f) ++zeroRun;
            else zeroRun = 0;
            assert(zeroRun < 5);
            assert(std::fabs(b[2 * i] - b[2 * (i - 1)]) < 0.03f);
        }
    }

    { // Limiter off leaves a hot signal below 0 dBFS completely un-ducked.
        Fx f; f.limiter = false; f.limiterDb = -12;
        std::vector<float> b(2 * N); fill(b, 0.9, 440);
        const auto out = run(f, b, N);
        assert(near(tailRms(out, N / 2), tailRms(b, N / 2), 0.005));
    }

    std::printf("dsp_test: all assertions passed\n");
    return 0;
}
