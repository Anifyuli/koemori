#include "micfx.h"
#include <algorithm>
#include <complex>
#include <cstring>

namespace {
constexpr double kPi = 3.14159265358979323846;

// In-place iterative radix-2 FFT; n must be a power of two.
void fft(std::vector<std::complex<double>> &a, bool inverse)
{
    const size_t n = a.size();
    for (size_t i = 1, j = 0; i < n; ++i) {
        size_t bit = n >> 1;
        for (; j & bit; bit >>= 1) j ^= bit;
        j ^= bit;
        if (i < j) std::swap(a[i], a[j]);
    }
    for (size_t len = 2; len <= n; len <<= 1) {
        const double ang = 2 * kPi / len * (inverse ? 1 : -1);
        const std::complex<double> wl(std::cos(ang), std::sin(ang));
        for (size_t i = 0; i < n; i += len) {
            std::complex<double> w(1);
            for (size_t j = 0; j < len / 2; ++j) {
                const auto u = a[i + j], v = a[i + j + len / 2] * w;
                a[i + j] = u + v;
                a[i + j + len / 2] = u - v;
                w *= wl;
            }
        }
    }
    if (inverse)
        for (auto &x : a) x /= double(n);
}
} // namespace

MicFx::MicFx(double rate) { setRate(rate); }

void MicFx::setRate(double rate)
{
    rate_ = rate > 0 ? rate : 48000;
    n_ = 2048;
    hop_ = 512;
    win_.resize(n_);
    for (int i = 0; i < n_; ++i) win_[i] = 0.5 - 0.5 * std::cos(2 * kPi * i / n_); // periodic Hann: COLA at hop n/4
    // Overlap-add normalisation: output position p = k*hop+j is covered by the
    // frames starting at p, p-hop, p-2hop, p-3hop, tapping the window at local
    // indices j, j+hop, j+2hop, j+3hop.
    tap_.resize(hop_);
    for (int j = 0; j < hop_; ++j) {
        double s = 0;
        for (int m = 0; m < 4; ++m) {
            const double w = win_[j + m * hop_];
            s += w * w;
        }
        tap_[j] = s;
    }
    for (auto &c : ch_) {
        c.fifo.clear();
        c.ring.assign(n_, 0);
        c.noise.assign(n_ / 2 + 1, 0);
        c.gain.assign(n_ / 2 + 1, 1);
        c.framesDone = 0;
        c.primed = false;
    }
    out_[0].clear();
    out_[1].clear();
    if (int(frameBuf_.size()) != n_) frameBuf_.resize(n_);
    env_ = agcEnv_ = essEnv_ = limEnv_ = 0;
    envDb_ = -120;
    agcGainDb_ = gateGainDb_ = compGainDb_ = essGainDb_ = limGainDb_ = curGainDb_ = 0;
    hpRate_ = false;
    setHpRate();
}

void MicFx::setHpRate()
{
    for (auto &h : hp_) {
        // RBJ high-pass ~5.5 kHz, Butterworth: the de-esser's side chain.
        const double w0 = 2 * kPi * 5500 / rate_, cw = std::cos(w0), sw = std::sin(w0);
        const double alpha = sw / (2 * 0.7071), a0 = 1 + alpha;
        h.b0 = (1 + cw) / 2 / a0; h.b1 = -(1 + cw) / a0; h.b2 = (1 + cw) / 2 / a0;
        h.a1 = -2 * cw / a0; h.a2 = (1 - alpha) / a0;
        h.x1 = h.x2 = h.y1 = h.y2 = 0;
    }
    hpRate_ = true;
}

double MicFx::hpRun(Hp &h, double x) const
{
    const double y = h.b0 * x + h.b1 * h.x1 + h.b2 * h.x2 - h.a1 * h.y1 - h.a2 * h.y2;
    h.x2 = h.x1; h.x1 = x; h.y2 = h.y1; h.y1 = y;
    return y;
}

void MicFx::set(const Fx &f)
{
    // Toggling the noise reducer changes the stream's latency: drop the queued
    // audio on both sides so old and new paths never mix.
    if (f.noiseReduction != fx_.noiseReduction) {
        for (auto &c : ch_) { c.fifo.clear(); c.ring.assign(n_, 0); c.framesDone = 0; c.primed = false; }
        out_[0].clear(); out_[1].clear();
    }
    fx_ = f;
}

// One spectral frame in place: window -> FFT -> per-bin noise estimate and gain
// -> IFFT -> window. The caller overlap-adds the result.
void MicFx::specFrame(Channel &c, float *buf)
{
    static thread_local std::vector<std::complex<double>> X;
    if (int(X.size()) != n_) X.resize(n_);
    for (int i = 0; i < n_; ++i) X[i] = std::complex<double>(buf[i] * win_[i], 0);
    ::fft(X, false);
    const int bins = n_ / 2 + 1;
    const double amount = fx_.nrAmount;
    const double beta = 1.6 + 1.8 * amount;          // oversubtraction factor
    const double floorGain = 1.0 - 0.92 * amount;    // deepest suppression, ~ -22 dB
    for (int k = 1; k < bins - 1; ++k) {
        const double mag = std::abs(X[k]);
        float &nz = c.noise[k];
        if (!c.primed) nz = mag * 0.4;
        else if (mag < nz) nz = mag;   // fast downward adapt
        else nz *= 1.0006;             // slow upward creep: noise, not voice
        const double snr = mag / (nz + 1e-7);
        double desired = std::clamp(1.0 - beta / std::max(snr, 1.0) * amount, floorGain, 1.0);
        float &g = c.gain[k];
        g += (desired - g) * (desired < g ? 0.5 : 0.03); // fast suppress, slow recover
        X[k] *= g;
        X[n_ - k] *= g;
    }
    c.primed = true;
    ::fft(X, true);
    for (int i = 0; i < n_; ++i) buf[i] = float(std::real(X[i]) * win_[i]);
}

void MicFx::process(float *data, long frames)
{
    if (frames <= 0) return;
    const Fx &f = fx_;
    if (!hpRate_) setHpRate();

    // Stage A coefficients: trim smoothing, AGC, shared envelope.
    const double trimK = std::exp(-1.0 / (rate_ * 0.010));
    const double agcA = std::exp(-1.0 / (rate_ * 0.150));
    const double agcR = std::exp(-1.0 / (rate_ * 0.900));
    const double envA = std::exp(-1.0 / (rate_ * 0.005));
    const double envR = std::exp(-1.0 / (rate_ * 0.120));
    if (int(x1_.size()) < int(frames) * 2) x1_.resize(size_t(frames) * 2);

    const double trimLin = std::pow(10.0, f.gainDb / 20);
    for (long i = 0; i < frames; ++i) {
        const double l = data[2 * i], r = data[2 * i + 1];
        const double peak = std::max(std::fabs(l), std::fabs(r));
        curGainDb_ += (f.gainDb - curGainDb_) * (1 - trimK);
        // AGC measures the trimmed signal, so manual gain and AGC compose sanely.
        const double tpeak = peak * trimLin;
        agcEnv_ = tpeak > agcEnv_ ? agcEnv_ + (tpeak - agcEnv_) * (1 - agcA)
                                 : agcEnv_ + (tpeak - agcEnv_) * (1 - agcR);
        const double agcDb = 20 * std::log10(agcEnv_ + 1e-7);
        const double want = f.agc ? std::clamp(f.agcDb - agcDb, -30.0, 24.0) : 0.0;
        agcGainDb_ += (want - agcGainDb_) * (1 - (want < agcGainDb_ ? agcA : agcR));
        const double g = std::pow(10.0, (curGainDb_ + agcGainDb_) / 20);
        x1_[2 * i] = float(l * g);
        x1_[2 * i + 1] = float(r * g);
    }

    // Spectral noise reduction: gained samples queue per channel; every hop_ of
    // input one frame is filtered and hop_ samples are emitted to out_. With NR
    // off the queue is bypassed entirely (no added latency).
    for (int c = 0; c < 2; ++c) {
        auto &q = f.noiseReduction ? ch_[c].fifo : out_[c];
        if (f.noiseReduction) {
            for (long i = 0; i < frames; ++i) q.push_back(x1_[2 * i + c]);
            while (q.size() >= size_t(n_)) {
                for (int j = 0; j < n_; ++j) frameBuf_[j] = q[j];
                specFrame(ch_[c], frameBuf_.data());
                const long start = ch_[c].framesDone * hop_;
                for (int j = 0; j < n_; ++j) ch_[c].ring[(start + j) % n_] += frameBuf_[j];
                for (int j = 0; j < hop_; ++j) {
                    const long p = start + j;
                    out_[c].push_back(float(ch_[c].ring[p % n_] / tap_[j]));
                    ch_[c].ring[p % n_] = 0;
                }
                ch_[c].framesDone++;
                q.erase(q.begin(), q.begin() + hop_);
            }
        } else {
            for (long i = 0; i < frames; ++i) out_[c].push_back(x1_[2 * i + c]);
        }
    }

    // Stage C: dynamics on the post-NR stream. It lags input by the NR latency,
    // so the queue can be short at stream start: pad with silence.
    const long avail = std::min(long(out_[0].size()), long(out_[1].size()));
    const double gateA = std::exp(-1.0 / (rate_ * 0.010));
    const double gateR = std::exp(-1.0 / (rate_ * 0.150));
    const double essA = std::exp(-1.0 / (rate_ * 0.003));
    const double essR = std::exp(-1.0 / (rate_ * 0.080));
    const double compA = std::exp(-1.0 / (rate_ * std::max(0.5, f.compAttackMs) / 1000.0));
    const double compR = std::exp(-1.0 / (rate_ * std::max(5.0, f.compReleaseMs) / 1000.0));
    const double limA = std::exp(-1.0 / (rate_ * 0.002));
    const double limR = std::exp(-1.0 / (rate_ * 0.090));
    const double limEnvA = std::exp(-1.0 / (rate_ * 0.001));
    const double limEnvR = std::exp(-1.0 / (rate_ * 0.060));

    for (long i = 0; i < frames; ++i) {
        float l = 0, r = 0;
        if (i < avail) {
            l = out_[0].front(); r = out_[1].front();
            out_[0].pop_front(); out_[1].pop_front();
        }

        const double peak = std::max(std::fabs(l), std::fabs(r));
        env_ = peak > env_ ? env_ + (peak - env_) * (1 - envA) : env_ + (peak - env_) * (1 - envR);
        envDb_ = 20 * std::log10(env_ + 1e-7);

        // Gate: downward expander, ~4:1 below the threshold.
        const double wantGate = (f.gate && envDb_ < f.gateDb) ? -60.0 : 0.0; // close fully below threshold
        gateGainDb_ += (wantGate - gateGainDb_) * (1 - (wantGate < gateGainDb_ ? gateA : gateR));

        // De-esser: gain on the ~5.5 kHz+ band only, reconstructed by subtraction.
        const double hpl = hpRun(hp_[0], l), hpr = hpRun(hp_[1], r);
        const double essPeak = std::max(std::fabs(hpl), std::fabs(hpr));
        essEnv_ = essPeak > essEnv_ ? essEnv_ + (essPeak - essEnv_) * (1 - essA)
                                   : essEnv_ + (essPeak - essEnv_) * (1 - essR);
        const double essDb = 20 * std::log10(essEnv_ + 1e-7);
        const double wantEss = (f.deesser && essDb > f.deessDb) ? -std::min(essDb - f.deessDb, 24.0) * 0.9 : 0.0;
        essGainDb_ += (wantEss - essGainDb_) * (1 - (wantEss < essGainDb_ ? essA : essR));
        const double essG = std::pow(10.0, essGainDb_ / 20);
        l -= float(hpl * (1 - essG));
        r -= float(hpr * (1 - essG));

        // Compressor.
        const double wantComp = (f.compressor && f.compRatio > 1 && envDb_ > f.compDb)
                                    ? -(envDb_ - f.compDb) * (1 - 1 / f.compRatio)
                                    : 0.0;
        compGainDb_ += (wantComp - compGainDb_) * (1 - (wantComp < compGainDb_ ? compA : compR));

        // Limiter: fast peak follower into a hard ceiling.
        limEnv_ = peak > limEnv_ ? limEnv_ + (peak - limEnv_) * (1 - limEnvA)
                                : limEnv_ + (peak - limEnv_) * (1 - limEnvR);
        const double wantLim = std::min(0.0, f.limiterDb - 20 * std::log10(limEnv_ + 1e-7));
        limGainDb_ += (wantLim - limGainDb_) * (1 - (wantLim < limGainDb_ ? limA : limR));

        const double g = std::pow(10.0, (gateGainDb_ + compGainDb_ + limGainDb_) / 20);
        double ol = l * g, orr = r * g;
        if (f.limiter) { // brick-wall safety: the follower can overshoot on transients
            const double c = std::pow(10.0, f.limiterDb / 20);
            ol = std::clamp(ol, -c, c);
            orr = std::clamp(orr, -c, c);
        }
        data[2 * i] = float(ol);
        data[2 * i + 1] = float(orr);
    }
}
