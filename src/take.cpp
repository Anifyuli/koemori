#include "take.h"
#include "controller.h"
#include "pulse.h"

#include <pulse/simple.h>
#include <QDebug>
#include <algorithm>
#include <cmath>

namespace {
constexpr int kRate = 48000;
constexpr int kChannels = 2;
constexpr const char *kStream = "Koemori test";
constexpr uint32_t kFrameCap = kRate * 120; // two minutes of stereo float32 is ~92 MB; cap there
} // namespace

Take::Take(Controller *ctl, QObject *parent) : QObject(parent), ctl_(ctl) {}

Take::~Take()
{
    stop();
    playStop_ = true;
    if (recThread_.joinable()) recThread_.join();
    if (playThread_.joinable()) playThread_.join();
}

void Take::clear()
{
    if (recActive_ || playActive_) return;
    buf_.clear();
    secs_ = 0;
    have_ = false;
    emit stateChanged();
}

void Take::record()
{
    if (playActive_) return;
    if (recActive_) { stop(); return; }
    if (recThread_.joinable()) recThread_.join(); // reap previous finished run
    buf_.clear();
    secs_ = 0;
    liveSecs_ = 0;
    have_ = false;
    recActive_ = true;
    level_ = 0;
    emit stateChanged();
    const QString target = ctl_->enabled() ? QStringLiteral("koemori_mic")
                                           : ctl_->source(); // "" = default source
    recThread_ = std::thread(&Take::recordMain, this, target);
}

void Take::stop()
{
    if (!recActive_) return;
    recActive_ = false; // the worker notices and closes the stream
    Pulse::get().killSourceOutputs(kStream); // or never would, on a mic that went silent
    if (recThread_.joinable()) recThread_.join();
    secs_ = double(buf_.size()) / (kRate * kChannels);
    emit stateChanged();
    emit levelChanged();
}

void Take::play()
{
    if (recActive_ || playActive_ || buf_.empty()) return;
    if (playThread_.joinable()) playThread_.join(); // reap previous finished run
    playActive_ = true;
    playStop_ = false;
    emit stateChanged();
    playThread_ = std::thread(&Take::playMain, this);
}

void Take::recordMain(const QString &target)
{
    pa_sample_spec ss{PA_SAMPLE_FLOAT32LE, kRate, kChannels};
    const pa_buffer_attr attr{uint32_t(-1), uint32_t(-1), uint32_t(-1), uint32_t(-1), uint32_t(kRate * kChannels * 4 / 10)};
    int err = 0;
    pa_simple *rec = pa_simple_new(nullptr, "Koemori test", PA_STREAM_RECORD,
                                   target.isEmpty() ? nullptr : target.toUtf8().constData(),
                                   kStream, &ss, nullptr, &attr, &err);
    if (!rec && !target.isEmpty()) { // named source may be a PipeWire node pa_simple can't see; fall back to default
        qWarning("Koemori: test record on '%s' failed (%d); trying default source", qPrintable(target), err);
        err = 0;
        rec = pa_simple_new(nullptr, "Koemori test", PA_STREAM_RECORD, nullptr,
                            kStream, &ss, nullptr, &attr, &err);
    }
    if (!rec) {
        qWarning("Koemori: test record failed (%d)", err);
        recActive_ = false;
        QMetaObject::invokeMethod(this, &Take::stateChanged, Qt::QueuedConnection);
        return;
    }
    std::vector<float> chunk(kRate / 10 * kChannels); // 100 ms
    while (recActive_) {
        if (pa_simple_read(rec, chunk.data(), chunk.size() * sizeof(float), &err) < 0) break;
        const size_t room = size_t(kFrameCap) * kChannels - buf_.size();
        const size_t n = std::min(room, chunk.size());
        buf_.insert(buf_.end(), chunk.begin(), chunk.begin() + n);
        have_ = true;
        if (n < chunk.size()) break; // cap reached
        liveSecs_ = double(buf_.size()) / (kRate * kChannels);
        double pk = 0;
        for (float v : chunk) pk = std::max(pk, double(std::abs(v)));
        level_ = std::clamp(20 * std::log10(std::max(pk, 1e-6)) / 60 + 1, 0.0, 1.0); // -60..0 dBFS -> 0..1
        QMetaObject::invokeMethod(this, &Take::levelChanged, Qt::QueuedConnection);
    }
    pa_simple_free(rec);
    // Fade edges to avoid click/pop at start/stop (abrupt discontinuity).
    const size_t fade = std::min(buf_.size() / (2 * kChannels), size_t(kRate / 50 * kChannels)); // 20 ms
    for (size_t i = 0; i < fade; i += kChannels) {
        const float g = float(i) / float(std::max<size_t>(1, fade - kChannels));
        buf_[i] *= g;
        buf_[i + 1] *= g;
        const size_t j = buf_.size() - fade + i;
        const float g2 = 1.0f - g;
        buf_[j] *= g2;
        buf_[j + 1] *= g2;
    }
    recActive_ = false;
    level_ = 0;
    QMetaObject::invokeMethod(this, [this] {
        secs_ = double(buf_.size()) / (kRate * kChannels);
        emit stateChanged();
        emit levelChanged();
    }, Qt::QueuedConnection);
}

void Take::playMain()
{
    pa_sample_spec ss{PA_SAMPLE_FLOAT32LE, kRate, kChannels};
    const pa_buffer_attr attr{uint32_t(-1), uint32_t(-1), uint32_t(-1), uint32_t(-1), uint32_t(kRate * kChannels * 4 / 10)};
    int err = 0;
    pa_simple *play = pa_simple_new(nullptr, "Koemori test", PA_STREAM_PLAYBACK, nullptr,
                                    kStream, &ss, nullptr, &attr, &err);
    if (!play) {
        qWarning("Koemori: test playback failed (%d)", err);
        playActive_ = false;
        QMetaObject::invokeMethod(this, &Take::stateChanged, Qt::QueuedConnection);
        return;
    }
    const size_t chunkFrames = kRate / 20; // 50 ms writes: stop reacts quickly
    std::vector<float> chunk(chunkFrames * kChannels);
    const size_t fadeFrames = std::min(buf_.size() / (2 * kChannels), size_t(kRate / 50)); // 20 ms
    size_t pos = 0;
    while (pos < buf_.size() && !playStop_) {
        const size_t n = std::min(chunk.size(), buf_.size() - pos);
        std::copy_n(buf_.begin() + pos, n, chunk.begin());
        // Safety fade at edges (covers old takes / any residual discontinuity).
        for (size_t i = 0; i < n; i += kChannels) {
            const size_t frame = (pos + i) / kChannels;
            const size_t total = buf_.size() / kChannels;
            float g = 1.0f;
            if (frame < fadeFrames) g = float(frame) / float(std::max<size_t>(1, fadeFrames));
            else if (frame + fadeFrames > total) g = float(total - frame) / float(std::max<size_t>(1, fadeFrames));
            chunk[i] *= g;
            chunk[i + 1] *= g;
        }
        if (pa_simple_write(play, chunk.data(), n * sizeof(float), &err) < 0) break;
        pos += n;
    }
    pa_simple_drain(play, &err); // play out what is buffered, then close
    pa_simple_free(play);
    playActive_ = false;
    QMetaObject::invokeMethod(this, &Take::stateChanged, Qt::QueuedConnection);
}
