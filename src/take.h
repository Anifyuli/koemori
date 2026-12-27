#pragma once
#include <QLoggingCategory>
#include <QObject>
#include <atomic>
#include <thread>
#include <vector>

class Controller;

// A quick "test your voice" take: record the processed input (the FX virtual
// source when they are on, the raw source when off), then play it back.
// Everything stays in memory; nothing touches the disk.
class Take : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool recording READ recording NOTIFY stateChanged)
    Q_PROPERTY(bool playing READ playing NOTIFY stateChanged)
    Q_PROPERTY(bool ready READ ready NOTIFY stateChanged)
    Q_PROPERTY(double seconds READ seconds NOTIFY levelChanged)
    Q_PROPERTY(double level READ level NOTIFY levelChanged)

public:
    explicit Take(Controller *ctl, QObject *parent = nullptr);
    ~Take() override;

    bool recording() const { return recActive_; }
    bool playing() const { return playActive_; }
    bool ready() const { return have_; }
    double seconds() const { return recActive_ ? double(liveSecs_) : secs_; }
    double level() const { return level_; }

    Q_INVOKABLE void record();  // start; call again to stop and keep the take
    Q_INVOKABLE void stop();
    Q_INVOKABLE void play();
    Q_INVOKABLE void clear();

signals:
    void stateChanged();
    void levelChanged();

private:
    void recordMain(const QString &target);
    void playMain();

    Controller *ctl_;
    std::atomic<bool> recActive_{false}, playActive_{false}, playStop_{false};
    std::atomic<double> level_{0};
    std::thread recThread_, playThread_;
    std::vector<float> buf_; // interleaved stereo, 48 kHz float32
    std::atomic<double> liveSecs_{0}; // written by the worker; GUI reads it race-free
    std::atomic<bool> have_{false};  // a take exists (set by the worker, read by the GUI)
    double secs_ = 0;
};
