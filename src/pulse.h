#pragma once
#include <QHash>
#include <QList>
#include <QObject>
#include <QString>

// One lasting connection to the sound server over libpulse: PulseAudio itself, or
// PipeWire through pipewire-pulse. Calls block until the server answers (well under a
// millisecond); use from the GUI thread. Without a server they return nothing.
struct SourceInfo { // an input device (microphone, line-in, ...)
    QString name, description;
    QString port, portDescription; // the active one, when there is a choice (built-in or jack)
    int index = 0;
    double volume = 100; // percent
    QHash<QString, QString> props;
    QString nodeName() const { return props.value("node.name"); } // PipeWire node, when known
};

struct SourceOutputInfo { // an app's recording stream
    quint32 index = 0, source = 0;
    QHash<QString, QString> props;
    QString spec; // "float32le 2ch 48000Hz"
    double volume = 100, latencyMs = 0;
    bool muted = false, paused = false;
    // The name an app is listed and excluded by.
    QString appName() const { return props.value("application.name", props.value("node.name")); }
    // The meters, the voice test and the FX chain itself: never listed, never moved.
    // By name, not process id: those repeat between Flatpak sandboxes.
    bool ours() const { return appName().startsWith("koemori", Qt::CaseInsensitive) || props.value("node.name").startsWith("koemori"); }
};

class Pulse : public QObject {
    Q_OBJECT
public:
    static Pulse &get();

    bool isPipeWire();
    QList<SourceInfo> sources();          // real inputs; monitor sources are skipped
    QString defaultSource();
    void setSourceVolume(const QString &name, double percent);
    QList<SourceOutputInfo> sourceOutputs();
    void moveSourceOutput(quint32 index, const QString &source);
    void setSourceOutputVolume(quint32 index, double percent);
    void setSourceOutputMuted(quint32 index, bool muted);
    void killSourceOutputs(const QString &mediaName); // our own recording streams with this name
    bool loadModule(const QString &name, const QString &args);
    void unloadModules(const QString &argsContain);

signals:
    void sourceOutputsChanged(bool added); // apps recording; added: a new one
    void sourcesChanged();                 // sources, cards or the default; also after a reconnect
    void lost();                           // connection gone; reconnects by itself

private:
    Pulse();
    ~Pulse() override;
    struct Private;
    Private *d;
};
