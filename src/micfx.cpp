#include "micfx.h"
#include <algorithm>
#include <cmath>

extern "C" {
#include "rnnoise.h"
}

static constexpr double kPauseDb = -55; // below this nobody is talking, for the AGC

static double toDb(double x) { return 20 * std::log10(x + 1e-7); }

MicFx::MicFx(double rate) : rate_(rate > 0 ? rate : 48000), pitch_(rate_)
{
    for (Channel &c : ch_) c.rn = rnnoise_create(nullptr);
    reset();
}

MicFx::~MicFx()
{
    for (Channel &c : ch_) rnnoise_destroy(c.rn);
}

void MicFx::reset()
{
    clearNr();
    pitch_.reset();
    inEnv_ = env_ = agcEnv_ = essEnv_ = limEnv_ = 0;
    agcGainDb_ = gateGainDb_ = compGainDb_ = essGainDb_ = limGainDb_ = curGainDb_ = 0;
    for (LowCut &c : low_) c = LowCut(rate_);
    for (Hp &h : hp_) {
        // RBJ high-pass ~5.5 kHz, Butterworth: the de-esser's side chain.
        const double w0 = 2 * M_PI * 5500 / rate_, cw = std::cos(w0), sw = std::sin(w0);
        const double alpha = sw / (2 * 0.7071), a0 = 1 + alpha;
        h = {(1 + cw) / 2 / a0, -(1 + cw) / a0, (1 + cw) / 2 / a0, -2 * cw / a0, (1 - alpha) / a0};
    }
}

// Forgets the queued audio. RNNoise itself keeps one frame on each side of its FFT:
// silence flushes it, without the allocations of a new state.
void MicFx::clearNr()
{
    pos_ = 0;
    for (Channel &c : ch_) {
        c.in.fill(0);
        denoise(c);
        denoise(c);
        c.dry.fill(0);
        c.out.fill(0);
    }
}

void MicFx::set(const Fx &f)
{
    // Toggling the noise reducer changes the stream's latency: start it empty, so old
    // audio never comes back.
    if (f.noiseReduction && !fx_.noiseReduction) {
        clearNr();
        for (LowCut &c : low_) c = LowCut(rate_);
    }
    if (f.mute && !fx_.mute) pitch_.reset(); // nothing from before the mute comes out after it
    fx_ = f;
}

// A full input frame -> the next output frame.
void MicFx::denoise(Channel &c)
{
    float buf[kFrame];
    for (int i = 0; i < kFrame; ++i) buf[i] = c.in[i] * 32768.0f;
    rnnoise_process_frame(c.rn, buf, buf);
    // The untouched part has to be as late as the cleaned one, or the mix is a comb filter.
    const float mix = float(std::clamp(fx_.nrAmount, 0.0, 1.0));
    for (int i = 0; i < kFrame; ++i) c.out[i] = c.dry[i] * (1 - mix) + buf[i] / 32768.0f * mix;
    c.dry = c.in;
}

void MicFx::process(float *data, long frames)
{
    const Fx &f = fx_;
    if (f.mute) {
        std::fill_n(data, std::max(0L, frames) * 2, 0.0f);
        return;
    }
    const auto coef = [this](double ms) { return 1 - std::exp(-1000.0 / (rate_ * ms)); };
    // One-pole follower: `up` while rising, `down` while falling.
    const auto follow = [](double &state, double to, double up, double down) { state += (to - state) * (to > state ? up : down); };
    const auto run = [](Hp &h, double x) {
        const double y = h.b0 * x + h.b1 * h.x1 + h.b2 * h.x2 - h.a1 * h.y1 - h.a2 * h.y2;
        h.x2 = h.x1; h.x1 = x; h.y2 = h.y1; h.y1 = y;
        return y;
    };
    const double trim = coef(10), agcA = coef(150), agcR = coef(900), envA = coef(5), envR = coef(120);
    const double gateOpen = coef(3), gateClose = coef(150), essA = coef(3), essR = coef(80);
    const double compA = coef(std::max(0.5, f.compAttackMs)), compR = coef(std::max(5.0, f.compReleaseMs));
    const double limA = coef(2), limR = coef(90), limEnvA = coef(1), limEnvR = coef(60);
    const double ratio = f.pitch == 0 ? 1 : std::pow(2.0, f.pitch / 12);
    const double trimLin = std::pow(10.0, f.gainDb / 20);

    for (long i = 0; i < frames; ++i) {
        if (f.noiseReduction) // before anything that goes by level
            for (int c = 0; c < 2; ++c) data[2 * i + c] = float(low_[c].run(data[2 * i + c]));

        // Input trim and AGC. The AGC measures the trimmed signal, so the two compose sanely,
        // and stands still in a pause: otherwise it would pull the room noise up.
        const double inPeak = std::max(std::fabs(data[2 * i]), std::fabs(data[2 * i + 1])) * trimLin;
        follow(curGainDb_, f.gainDb, trim, trim);
        follow(inEnv_, inPeak, envA, envR);
        if (!f.agc) {
            follow(agcGainDb_, 0, agcR, agcA);
        } else if (toDb(inEnv_) > kPauseDb) {
            follow(agcEnv_, inPeak, agcA, agcR);
            follow(agcGainDb_, std::clamp(f.agcDb - toDb(agcEnv_), -30.0, 24.0), agcR, agcA);
        }
        const float inGain = float(std::pow(10.0, (curGainDb_ + agcGainDb_) / 20));
        float l = data[2 * i] * inGain, r = data[2 * i + 1] * inGain;

        // Noise reduction: swap this sample for the one a frame ago, a full frame at a time.
        if (f.noiseReduction) {
            ch_[0].in[pos_] = l;
            ch_[1].in[pos_] = r;
            l = ch_[0].out[pos_];
            r = ch_[1].out[pos_];
            if (++pos_ == kFrame) {
                pos_ = 0;
                for (Channel &c : ch_) denoise(c);
            }
        }

        pitch_.run(l, r, ratio); // after the noise reducer, which knows natural voices

        const double peak = std::max(std::fabs(l), std::fabs(r));
        follow(env_, peak, envA, envR);
        const double envDb = toDb(env_);

        // Gate: ~1.75:1 downward expander, at most 24 dB. Opens at once so words keep
        // their first consonant, closes slowly.
        const double wantGate = f.gate && envDb < f.gateDb ? -std::min((f.gateDb - envDb) * 0.75, 24.0) : 0.0;
        follow(gateGainDb_, wantGate, gateOpen, gateClose);

        // De-esser: gain on the ~5.5 kHz+ band only, reconstructed by subtraction.
        const double hpl = run(hp_[0], l), hpr = run(hp_[1], r);
        const double essPeak = std::max(std::fabs(hpl), std::fabs(hpr));
        follow(essEnv_, essPeak, essA, essR);
        const double essDb = toDb(essEnv_);
        const double wantEss = (f.deesser && essDb > f.deessDb) ? -std::min(essDb - f.deessDb, 24.0) * 0.9 : 0.0;
        follow(essGainDb_, wantEss, essR, essA);
        const double essG = std::pow(10.0, essGainDb_ / 20);
        l -= float(hpl * (1 - essG));
        r -= float(hpr * (1 - essG));

        // Compressor.
        const double wantComp = (f.compressor && f.compRatio > 1 && envDb > f.compDb)
                                    ? -(envDb - f.compDb) * (1 - 1 / f.compRatio)
                                    : 0.0;
        follow(compGainDb_, wantComp, compR, compA);

        // Limiter: fast peak follower into a hard ceiling, on what the stages above leave.
        const double g = std::pow(10.0, (gateGainDb_ + compGainDb_) / 20);
        follow(limEnv_, std::max(std::fabs(l), std::fabs(r)) * g, limEnvA, limEnvR);
        const double wantLim = f.limiter ? std::min(0.0, f.limiterDb - toDb(limEnv_)) : 0.0;
        follow(limGainDb_, wantLim, limR, limA);
        const double limG = g * std::pow(10.0, limGainDb_ / 20);

        // Safety ceiling: always prevent digital overflow/clipping.
        // When limiter is on, honor its ceiling; when off, still cap at 0 dBFS.
        // Soft-saturate near the ceiling so accidental hot input (mic gain 100%)
        // degrades gently instead of hard-clipping into harsh distortion.
        const double ceilDb = f.limiter ? f.limiterDb : 0.0;
        const double c = std::pow(10.0, ceilDb / 20.0);
        auto softCeil = [c](double x) -> double {
            const double t = 0.75 * c;
            const double ax = std::fabs(x);
            if (ax <= t) return x;
            const double over = ax - t;
            const double knee = c - t;
            const double y = t + knee * std::tanh(over / knee);
            return x < 0 ? -y : y;
        };
        data[2 * i] = float(softCeil(l * limG));
        data[2 * i + 1] = float(softCeil(r * limG));
    }
}
