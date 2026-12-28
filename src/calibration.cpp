#include "calibration.h"
#include "controller.h"
#include "spectrum.h"
#include "tune.h"

static constexpr double kBlocks = Spectrum::kBlocksPerSecond;
static constexpr size_t kSettle = size_t(0.5 * kBlocks); // the click on the button, the first breath
static constexpr size_t kRoom = kSettle + size_t(3 * kBlocks), kVoice = kSettle + size_t(5 * kBlocks);

Calibration::Calibration(Controller *ctl, Spectrum *input, QObject *parent) : QObject(parent), ctl_(ctl)
{
    connect(input, &Spectrum::block, this, &Calibration::add);
    connect(input, &Spectrum::activeChanged, this, [this, input] { if (!input->active()) cancel(); });
    connect(ctl, &Controller::stateChanged, this, [this] { // another microphone: start over
        if (!step_.isEmpty() && ctl_->deviceKey() != source_) finish("input");
    });
    stalled_.setSingleShot(true);
    stalled_.setInterval(3000);
    connect(&stalled_, &QTimer::timeout, this, [this] { finish("input"); });
}

double Calibration::progress() const
{
    return step_ == "room" ? double(room_.size()) / kRoom : step_ == "voice" ? double(voice_.size()) / kVoice : 0;
}

void Calibration::start()
{
    room_.clear();
    voice_.clear();
    source_ = ctl_->deviceKey();
    step_ = "room";
    stalled_.start();
    emit changed();
}

void Calibration::cancel()
{
    stalled_.stop();
    step_.clear();
    emit changed();
}

void Calibration::add(double peak, bool clipped)
{
    if (step_.isEmpty()) return;
    stalled_.start();
    auto &blocks = step_ == "room" ? room_ : voice_;
    blocks.push_back(20 * std::log10(peak + 1e-5));
    if (step_ == "voice" && clipped) return finish("clipped");
    if (step_ == "room" && room_.size() >= kRoom) {
        step_ = "voice";
    } else if (step_ == "voice" && voice_.size() >= kVoice) {
        room_.erase(room_.begin(), room_.begin() + kSettle);
        voice_.erase(voice_.begin(), voice_.begin() + kSettle);
        const double room = levelOf(room_, 0.9), voice = levelOf(voice_, 0.9);
        if (!heardVoice(room, voice)) return finish("voice");
        ctl_->setSound(tune(ctl_->current(), room, voice));
        return finish({});
    }
    emit changed();
}

void Calibration::finish(const QString &problem)
{
    cancel();
    emit finished(problem);
}
