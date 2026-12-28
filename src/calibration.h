#pragma once
#include <QObject>
#include <QTimer>
#include <vector>

class Controller;
class Spectrum;

// Guided calibration: listens to the raw input's level, first the room, then the voice, and
// sets the effects to match. Only levels are looked at; nothing is recorded.
class Calibration : public QObject {
    Q_OBJECT
    Q_PROPERTY(QString step READ step NOTIFY changed) // "" | "room" | "voice"
    Q_PROPERTY(double progress READ progress NOTIFY changed) // of this step, 0..1

public:
    Calibration(Controller *ctl, Spectrum *input, QObject *parent = nullptr);
    QString step() const { return step_; }
    double progress() const;
    Q_INVOKABLE void start();
    Q_INVOKABLE void cancel();

signals:
    void changed();
    void finished(const QString &problem); // "" = done | "clipped" | "voice" | "input"

private:
    void add(double peak, bool clipped);
    void finish(const QString &problem);

    Controller *ctl_;
    QString step_, source_;
    std::vector<double> room_, voice_; // block peaks without rumble, dBFS
    QTimer stalled_;
};
