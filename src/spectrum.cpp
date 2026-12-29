#include "spectrum.h"
#include "lowcut.h"
#include "pulse.h"
#include <pulse/simple.h>
#include <algorithm>
#include <chrono>
#include <cmath>

using namespace std::chrono_literals;

namespace {
constexpr int kRate = 48000;
// PipeWire's default block: asking for less would tighten the deadline of every app recording.
constexpr int kHop = 1024;

// Band-pass biquad (RBJ, 0 dB peak), one per bar.
struct Biquad {
    double b0, a1, a2, x1 = 0, x2 = 0, y1 = 0, y2 = 0;
    explicit Biquad(double f0)
    {
        const double w0 = 2 * M_PI * f0 / kRate, alpha = std::sin(w0) / 4, a0 = 1 + alpha; // Q = 2
        b0 = alpha / a0;
        a1 = -2 * std::cos(w0) / a0;
        a2 = (1 - alpha) / a0;
    }
    double run(double x)
    {
        const double y = b0 * (x - x2) - a1 * y1 - a2 * y2;
        x2 = x1; x1 = x; y2 = y1; y1 = y;
        return y;
    }
};
} // namespace

Spectrum::Spectrum(QObject *parent) : QObject(parent), worker_(&Spectrum::capture, this) {}

Spectrum::~Spectrum()
{
    quit_ = true;
    worker_.join();
}

void Spectrum::setActive(bool on)
{
    if (on == active_) return;
    active_ = on;
    emit activeChanged();
}

void Spectrum::setSource(const QString &source)
{
    std::lock_guard l(m_);
    if (source.toStdString() == source_) return;
    source_ = source.toStdString();
    reconnect_ = true;
}

void Spectrum::capture()
{
    const pa_sample_spec ss{PA_SAMPLE_FLOAT32LE, kRate, 2};
    const pa_buffer_attr attr{uint32_t(-1), uint32_t(-1), uint32_t(-1), uint32_t(-1), 2 * kHop * sizeof(float)};
    while (!quit_) {
        std::string src;
        {
            std::lock_guard l(m_);
            src = source_;
            reconnect_ = false;
        }
        if (!active_ || src.empty()) { std::this_thread::sleep_for(100ms); continue; }
        pa_simple *s = pa_simple_new(nullptr, "Koemori meter", PA_STREAM_RECORD, src.c_str(), "Koemori level", &ss, nullptr, &attr, nullptr);
        if (!s) { std::this_thread::sleep_for(500ms); continue; }
        std::vector<Biquad> filters; // log-spaced, 80 Hz to 14 kHz
        for (int b = 0; b < kBars; ++b) filters.emplace_back(80 * std::pow(14000.0 / 80, (b + 0.5) / kBars));
        std::array<double, kBars> smooth{};
        LowCut low[2];
        float buf[2 * kHop];
        while (!quit_ && active_ && !reconnect_ && pa_simple_read(s, buf, sizeof buf, nullptr) >= 0) {
            double raw = 0, peak = 0;
            for (int i = 0; i < 2 * kHop; ++i) {
                raw = std::max(raw, double(std::fabs(buf[i])));
                peak = std::max(peak, std::fabs(low[i % 2].run(buf[i])));
            }
            for (int b = 0; b < kBars; ++b) { // of the mono mix
                double e = 0;
                for (int i = 0; i < kHop; ++i) {
                    const double y = filters[b].run(0.5 * (buf[2 * i] + buf[2 * i + 1]));
                    e += y * y;
                }
                smooth[b] = 0.2 * smooth[b] + 0.8 * std::min(1.0, 30 * std::sqrt(e / kHop)); // ~+30 dB, to see it
            }
            QMetaObject::invokeMethod(this, [this, smooth, peak, clipped = raw > 0.99] { show(smooth, peak, clipped); emit block(peak, clipped); }, Qt::QueuedConnection);
        }
        pa_simple_free(s);
        QMetaObject::invokeMethod(this, [this] { peak_ = 0; clip_.invalidate(); show({}, 0, false); }, Qt::QueuedConnection); // no stale motion
    }
}

void Spectrum::dealtWith()
{
    clip_.invalidate();
    dealt_.start();
    peak_ = 0;
    emit barsChanged();
}

void Spectrum::show(const std::array<double, kBars> &levels, double peak, bool clipped)
{
    // Blocks from before the change are still on their way for a moment.
    if (clipped && !(dealt_.isValid() && dealt_.elapsed() < 1000)) clip_.start();
    peak_ = std::min(1.0, std::max(peak, peak_ * 0.95)); // instant rise, ~20 dB/s fall
    bars_ = QVariantList(levels.begin(), levels.end());
    emit barsChanged();
}
