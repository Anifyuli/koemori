#include "spectrum.h"
#include "pulse.h"
#include <QDebug>
#include <QMetaObject>
#include <QTimer>
#include <pulse/error.h>
#include <pulse/simple.h>
#include <sys/prctl.h>
#include <array>
#include <algorithm>
#include <atomic>
#include <chrono>
#include <cstring>
#include <deque>
#include <mutex>
#include <thread>

Q_LOGGING_CATEGORY(lcKoemoriSpec, "koemori.spectrum", QtInfoMsg)

namespace {
constexpr int kChannels = 2;
constexpr uint32_t kRate = 48000;
constexpr uint32_t kFrames = 256;
constexpr int kBars = 24;
constexpr double kPi = 3.14159265358979323846;

// Second-order Butterworth band-pass biquads, one per bar.
struct Biquad { double b0, b1, b2, a1, a2, x1 = 0, x2 = 0, y1 = 0, y2 = 0; };

Biquad bandpass(double f0, double q)
{
    const double w0 = 2 * kPi * f0 / kRate, alpha = std::sin(w0) / (2 * q);
    const double cw = std::cos(w0), a0 = 1 + alpha;
    return {alpha / a0, 0, -alpha / a0, -2 * cw / a0, (1 - alpha) / a0};
}

void runBiquad(Biquad &b, const float *x, float *y, int n)
{
    for (int i = 0; i < n; ++i) {
        const double v = x[i];
        const double o = b.b0 * v + b.b1 * b.x1 + b.b2 * b.x2 - b.a1 * b.y1 - b.a2 * b.y2;
        b.x2 = b.x1; b.x1 = v; b.y2 = b.y1; b.y1 = o;
        y[i] = float(o);
    }
}

struct Filters {
    Biquad bars[kBars][kChannels];
    Filters()
    {
        // Log-spaced 80 Hz..14 kHz, bandwidth proportional to center frequency.
        for (int i = 0; i < kBars; ++i) {
            const double f0 = 80 * std::pow(14000.0 / 80, (i + 0.5) / kBars);
            for (int c = 0; c < kChannels; ++c) bars[i][c] = bandpass(f0, std::max(0.5, f0 / (f0 * 0.5)));
        }
    }
    std::array<double, kBars> level(const float *in)
    {
        std::array<double, kBars> mag{};
        for (int b = 0; b < kBars; ++b) {
            double sum[kChannels] = {};
            for (int c = 0; c < kChannels; ++c) {
                float y[kFrames];
                runBiquad(bars[b][c], in + c, y, kFrames); // channel c is every other frame? see below
                for (int i = 0; i < kFrames; ++i) sum[c] += double(y[i]) * y[i];
            }
            mag[b] = std::sqrt((sum[0] + sum[1]) / (2 * kFrames));
        }
        return mag;
    }
};
} // namespace

Spectrum::Spectrum(QObject *parent) : QObject(parent)
{
    worker_ = std::thread(&Spectrum::workerMain, this);
}

Spectrum::~Spectrum()
{
    running_ = false;
    if (worker_.joinable()) worker_.join();
}

void Spectrum::setTarget(const QString &source)
{
    auto *s = new QString(source);
    auto *old = pending_.exchange(s);
    delete old;
}

void Spectrum::restart(const QString &source) { setTarget(source); }

void Spectrum::workerMain()
{
    running_ = true;
    std::vector<float> buf(kFrames * kChannels);
    std::deque<float> hist;
    Filters filters;
    std::array<double, kBars> smooth{};
    QString target;
    std::atomic<int> gen{0};
    const auto next = [&] {
        // Wait for a (new) target or restart.
        auto *s = pending_.exchange(nullptr);
        if (s) { target = *s; delete s; ++gen; connected_ = false; }
    };
    next();
    while (running_) {
        next();
        // Empty target = follow default source.
        const QByteArray tgt = target.toUtf8();
        // Open a record stream on the target; reconnect every ~2 s while silent.
        pa_sample_spec ss{PA_SAMPLE_FLOAT32LE, kRate, kChannels};
        const pa_buffer_attr attr{uint32_t(-1), uint32_t(-1), uint32_t(-1), uint32_t(-1), uint32_t(kFrames * kChannels * 4)};
        int err = 0;
        pa_simple *rec = pa_simple_new(nullptr, "Koemori meter", PA_STREAM_RECORD, tgt.isEmpty() ? nullptr : tgt.constData(),
                                       "Koemori level", &ss, nullptr, &attr, &err);
        if (!rec) { std::this_thread::sleep_for(std::chrono::milliseconds(500)); continue; }
        connected_ = true;
        finish(true);
        std::fill(smooth.begin(), smooth.end(), 0.0);
        hist.clear();
        while (running_ && connected_) {
            if (paused_) { std::this_thread::sleep_for(std::chrono::milliseconds(120)); continue; }
            if (pa_simple_read(rec, buf.data(), buf.size() * sizeof(float), &err) < 0) { connected_ = false; break; }
            // Interleaved stereo -> per-channel arrays.
            std::array<float, kFrames> ch[kChannels];
            for (uint32_t i = 0; i < kFrames; ++i)
                for (int c = 0; c < kChannels; ++c) ch[c][i] = buf[i * kChannels + c];
            // Filters.level expects planar input; give it channel 0 in low half? Simplify: run per channel.
            std::array<double, kBars> mag{};
            for (int b = 0; b < kBars; ++b) {
                double e = 0;
                for (int c = 0; c < kChannels; ++c) {
                    float y[kFrames];
                    runBiquad(filters.bars[b][c], ch[c].data(), y, kFrames);
                    for (int i = 0; i < kFrames; ++i) e += double(y[i]) * y[i];
                }
                mag[b] = std::sqrt(e / (kChannels * kFrames));
            }
            for (int i = 0; i < kBars; ++i) smooth[i] = 0.55 * smooth[i] + 0.45 * mag[i] * 30; // ~+30 dB gain to view
            // Peak: block RMS over both channels.
            double sum = 0, pk = 0;
            for (float v : buf) { sum += double(v) * v; pk = std::max(pk, double(std::abs(v))); }
            const double rms = std::sqrt(sum / buf.size());
            const double db = 20 * std::log10(std::max(rms, 1e-6));
            hist.push_back(float(db));
            if (hist.size() > 30) hist.pop_front();
            QVariantList bars;
            for (double v : smooth) bars << qBound(0.0, v, 1.0);
            QMetaObject::invokeMethod(this, [this, bars, pk, db, h = hist]() mutable {
                if (bars != bars_) { bars_ = bars; emit barsChanged(); }
                peak_ = qBound(0.0, pk, 1.0); // linear peak 0..1
                emit peakChanged();
            }, Qt::QueuedConnection);
        }
        if (rec) pa_simple_free(rec);
        connected_ = false;
        // Clear bars on disconnect so stale motion doesn't linger.
        QMetaObject::invokeMethod(this, [this] {
            bars_.clear();
            peak_ = 0;
            emit barsChanged();
            emit peakChanged();
            emit stateChanged();
        }, Qt::QueuedConnection);
    }
}

void Spectrum::finish(bool ok)
{
    Q_UNUSED(ok);
    emit stateChanged();
}
