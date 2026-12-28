#pragma once
#include <QLoggingCategory>
#include <QObject>
#include <QString>
#include <QVariantList>
#include <atomic>
#include <thread>

// Live input level for the QML meter, tapped before the FX when they are off.
// Creates its own audio stream to `target` (source name; "" = default source).
// Its level is kept even when the virtual source exists, for the in-app meter.
class Spectrum : public QObject {
    Q_OBJECT
    Q_PROPERTY(QVariantList bars READ bars NOTIFY barsChanged)
    Q_PROPERTY(double peak READ peak NOTIFY peakChanged)
    Q_PROPERTY(bool active READ active WRITE setActive NOTIFY stateChanged)

public:
    explicit Spectrum(QObject *parent = nullptr);
    ~Spectrum() override;

    // target "" follows the default source.
    void setTarget(const QString &source);
    void restart(const QString &source); // retap a new source right away
    void setActive(bool on) { paused_ = !on; } // QML: capture only while it can be seen
    // Monotonic per-process sequence; QML ignores repeats.
    quint64 sequence() const { return seq_; }
    bool active() const { return connected_; }
    QVariantList bars() const { return bars_; }
    double peak() const { return peak_; }

signals:
    void barsChanged();
    void peakChanged();
    void stateChanged();

private:
    void workerMain();
    void finish(bool ok);

    std::atomic<bool> running_{false}, connected_{false}, paused_{false};
    std::atomic<QString *> pending_{nullptr}; // a new target while running
    std::thread worker_;
    QVariantList bars_;
    double peak_ = 0;
    quint64 seq_ = 0;
};
