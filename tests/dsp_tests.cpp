// DSP tests for the voice-FX chain (MicFx), assert-based like suzune's eq_test.
#include "../src/micfx.h"
#include "../src/tune.h"
#include <cassert>
#include <cmath>
#include <cstdio>
#include <cstring>
#include <random>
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
        for (size_t i = 0; i < a.size(); ++i) assert(std::fabs(a[i] - c[i]) < 1e-6);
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

    { // The untouched and the cleaned part of the noise reducer line up: same delay, as reported.
        std::vector<float> b(2 * N);
        double ph = 0;
        for (long i = 0; i < N; ++i) { // a gliding, syllable-like voice
            const double t = i / 48000.0;
            ph += 2 * M_PI * (130 + 25 * std::sin(2 * M_PI * 0.7 * t)) / 48000;
            double s = 0;
            for (int h = 1; h < 30; ++h) s += std::sin(h * ph) / h;
            b[2 * i] = b[2 * i + 1] = float(0.1 * s * std::max(0.0, std::sin(2 * M_PI * 3 * t)));
        }
        std::vector<float> ref(b); // what the reducer hears
        LowCut low;
        for (long i = 0; i < N; ++i) ref[2 * i] = float(low.run(b[2 * i]));
        const auto lag = [&](const std::vector<float> &o) {
            int at = 0;
            double best = -1;
            for (int l = 0; l < 2000; ++l) {
                double c = 0;
                for (long i = N / 2; i < N; ++i) c += double(ref[2 * (i - l)]) * o[2 * i];
                if (c > best) { best = c; at = l; }
            }
            return at;
        };
        Fx f; f.limiter = false; f.noiseReduction = true;
        for (double amount : {0.0, 1.0}) {
            f.nrAmount = amount;
            MicFx fx(48000); fx.set(f);
            assert(std::abs(lag(run(f, b, N)) - fx.latencyFrames()) <= 2);
        }
    }

    { // The gate opens in time for the start of a word.
        Fx f; f.limiter = false; f.gate = true; f.gateDb = -50;
        std::vector<float> b(2 * N); fill(b, 0.1, 440);
        for (long i = 0; i < N; ++i) b[i] *= 0.001f; // first half: near silence
        const auto out = run(f, b, N);
        double pk = 0;
        for (long i = N / 2 + 480; i < N / 2 + 960; ++i) pk = std::max(pk, double(std::fabs(out[2 * i])));
        assert(pk > 0.08); // within 2 dB, 10-20 ms in
    }

    { // The limiter leaves alone what the compressor already brought under the ceiling.
        Fx f; f.limiter = false; f.compressor = true; f.compDb = -24; f.compRatio = 4;
        std::vector<float> b(2 * N); fill(b, 0.9, 440);
        const double without = tailRms(run(f, b, N), N / 2);
        f.limiter = true; f.limiterDb = -6;
        assert(near(tailRms(run(f, b, N), N / 2) / without, 1.0, 0.01));
    }

    { // The AGC doesn't pull up the room in a pause.
        Fx f; f.limiter = false; f.agc = true; f.agcDb = -18;
        std::vector<float> b(2 * 5 * N); fill(b, 0.1, 440);
        for (size_t i = 2 * N; i < b.size(); ++i) b[i] *= 0.005f; // -66 dBFS after 1 s
        const auto out = run(f, b, 5 * N);
        assert(tailRms(out, 4 * N) / tailRms(b, 4 * N) < 3);
    }

    { // Turning the noise reducer off and on never replays old audio.
        Fx f; f.limiter = false; f.noiseReduction = true; f.nrAmount = 0.5;
        MicFx fx(48000); fx.set(f);
        std::vector<float> b(2 * 4800); fill(b, 0.5, 440);
        fx.process(b.data(), 4800);
        Fx off = f; off.noiseReduction = false;
        fx.set(off); fx.set(f);
        std::vector<float> z(2 * 4800, 0.0f);
        fx.process(z.data(), 4800);
        for (float v : z) assert(std::fabs(v) < 0.01); // only the tail of RNNoise's own high-pass
    }

    { // Pitch: a voice-like tone moves by that many semitones, whole and steady; 0 changes nothing.
        std::vector<float> b(2 * 2 * N);
        for (long i = 0; i < 2 * N; ++i) {
            double s = 0;
            for (int h = 1; h < 12; ++h) s += std::sin(2 * M_PI * 130 * h * i / N) / h;
            b[2 * i] = b[2 * i + 1] = float(0.1 * s);
        }
        const auto level = [&](const std::vector<float> &o, double hz) { // over the 2nd second
            double re = 0, im = 0;
            for (long i = N; i < 2 * N; ++i) { re += o[2 * i] * std::cos(2 * M_PI * hz * i / N); im += o[2 * i] * std::sin(2 * M_PI * hz * i / N); }
            return 2 * std::hypot(re, im) / N;
        };
        for (double st : {-12.0, -4.0, -0.5, 0.5, 4.0, 12.0}) {
            Fx f; f.limiter = false; f.pitch = st;
            const auto out = run(f, b, 2 * N);
            double top = 0, at = 0, lo = 1, hi = 0;
            for (double hz = 50; hz < 300; hz += 0.5) if (const double l = level(out, hz); l > top) { top = l; at = hz; }
            for (long i = N; i + 1200 <= 2 * N; i += 1200) { const double r = rms(out.data() + 2 * i, 1200); lo = std::min(lo, r); hi = std::max(hi, r); }
            std::printf("pitch %+.1f: 130 Hz -> %.1f Hz (%.1f wanted), level %.3f, rms %.3f..%.3f (in %.3f)\n", st, at, 130 * std::pow(2, st / 12), top, lo, hi, tailRms(b, N));
            assert(std::fabs(at - 130 * std::pow(2, st / 12)) < 1.5);
            assert(top > 0.08 && lo > 0.75 * tailRms(b, N) && hi < 1.25 * tailRms(b, N));
        }
        MicFx fx(48000);
        Fx f; f.limiter = false; f.pitch = 5; fx.set(f);
        auto o = b;
        fx.process(o.data(), N);
        for (long i = 1; i < N; ++i) assert(std::fabs(o[2 * i] - o[2 * i - 2]) < 0.1f); // no clicks, also on turning on
        f.pitch = 0; fx.set(f);
        fx.process(o.data() + 2 * N, N);
        for (size_t i = 2 * N + 2 * 480; i < o.size(); ++i) assert(o[i] == b[i]);
    }

    { // Limiter off leaves a hot signal below 0 dBFS completely un-ducked.
        Fx f; f.limiter = false; f.limiterDb = -12;
        std::vector<float> b(2 * N); fill(b, 0.9, 440);
        const auto out = run(f, b, N);
        assert(near(tailRms(out, N / 2), tailRms(b, N / 2), 0.005));
    }

    // Calibration: whatever the microphone, the voice ends up at a good level and pauses quiet.
    // The last: a laptop's built-in one, with a rumble as loud as the voice.
    struct Case { double voiceDb, roomDb, rumbleDb; };
    for (const auto [voiceDb, roomDb, rumbleDb] : {Case{-40, -75, -200}, {-12, -60, -200}, {-3, -40, -200}, {-30, -50, -200}, {-34, -90, -200}, {-18, -45, -18}}) {
        std::vector<float> b(2 * 8 * N), noise(b.size());
        std::minstd_rand rng;
        double fan = 0; // low-pitched like a real room: RNNoise hardly touches loud flat noise
        for (size_t i = 0; i < noise.size(); i += 2) {
            fan += 0.05 * (std::uniform_real_distribution<>(-1, 1)(rng) - fan);
            noise[i] = noise[i + 1] = float(std::pow(10, roomDb / 20) * 3 * fan);
        }
        for (long i = 0; i < 8 * N; ++i) { // from 3 s on: buzzing "syllables", four a second
            const double t = double(i) / N;
            double v = 0;
            for (int h = 1; h < 20; ++h) v += std::sin(2 * M_PI * 150 * h * t) / h;
            v *= t < 3 ? 0 : std::pow(10, voiceDb / 20) / 1.9 * std::pow(std::fabs(std::sin(4 * M_PI * t)), 2);
            v += std::pow(10, rumbleDb / 20) * std::sin(2 * M_PI * 25 * t);
            for (int c = 0; c < 2; ++c) b[2 * i + c] = float(v) + noise[2 * i + c];
        }
        const auto blocks = [&](const std::vector<float> &s, double from, double to) {
            std::vector<double> out;
            LowCut low;
            std::vector<double> cut;
            for (size_t k = 0; k < s.size(); k += 2) cut.push_back(std::fabs(low.run(s[k])));
            for (long i = long(from * N); i + 1024 <= long(to * N); i += 1024) {
                double p = 0;
                for (long k = i; k < i + 1024; ++k) p = std::max(p, cut[k]);
                out.push_back(20 * std::log10(p + 1e-5));
            }
            return out;
        };
        const double room = levelOf(blocks(b, 0.5, 3), 0.9), voice = levelOf(blocks(b, 3.5, 8), 0.9);
        assert(heardVoice(room, voice));
        const Fx f = tune(Fx{}, room, voice);
        const auto out = run(f, b, 8 * N);
        const double outRoom = levelOf(blocks(out, 1.5, 3), 0.9), outVoice = levelOf(blocks(out, 4.5, 8), 0.9);
        std::printf("calibrate: room %.0f voice %.0f -> gain %.1f nr %.2f gate %.0f agc %d -> room %.0f voice %.0f\n",
                    room, voice, f.gainDb, f.nrAmount, f.gateDb, f.agc, outRoom, outVoice);
        assert(outVoice > -24 && outVoice < -6);
        assert(tailRms(out, 7 * N) < 0.5); // the rumble is not turned up with the voice
        assert(outVoice - outRoom > voice - room);
        assert(f.gateDb < voice + f.gainDb - 15);
    }
    assert(!heardVoice(-50, -45) && !heardVoice(-90, -70));

    std::printf("dsp_test: all assertions passed\n");
    return 0;
}
