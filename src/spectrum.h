#pragma once
#include <QElapsedTimer>
#include <QObject>
#include <QString>
#include <QVariantList>
#include <array>
#include <atomic>
#include <mutex>
#include <string>
#include <thread>

// Live level and spectrum of one source, for the QML meters: one instance listens to the
// real input, another to the virtual microphone. Records only while active, so the
// microphone is let go when the window is hidden.
class Spectrum : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY activeChanged)
    Q_PROPERTY(QVariantList bars READ bars NOTIFY barsChanged)
    // Reached full scale (as recorded, rumble and all) in the last seconds: distorted for good, held so there is time to act.
    Q_PROPERTY(bool clipped READ clipped NOTIFY barsChanged)
    Q_PROPERTY(double peak READ peak NOTIFY barsChanged) // linear, 0..1; without rumble; falls back slowly

public:
    static constexpr double kBlocksPerSecond = 48000 / 1024.0;
    explicit Spectrum(QObject *parent = nullptr);
    ~Spectrum() override;

    bool active() const { return active_; }
    void setActive(bool on);
    void setSource(const QString &source); // "" = nothing to listen to
    QVariantList bars() const { return bars_; }
    double peak() const { return peak_; }
    bool clipped() const { return clip_.isValid() && clip_.elapsed() < 8000; }
    Q_INVOKABLE void dealtWith(); // the volume was just turned down: warn only if it clips again

signals:
    void activeChanged();
    void barsChanged();
    void block(double peak, bool clipped); // each block: its peak without rumble, linear

private:
    static constexpr int kBars = 24;
    void capture();
    void show(const std::array<double, kBars> &levels, double peak, bool clipped);

    std::atomic<bool> quit_{false}, active_{false}, reconnect_{false};
    std::mutex m_;
    std::string source_;
    QVariantList bars_;
    double peak_ = 0;
    QElapsedTimer clip_; // since the last clipped block
    QElapsedTimer dealt_; // since dealtWith()
    std::thread worker_; // last: starts when the rest is ready
};
