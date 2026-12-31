#pragma once
#include "backend.h"
#include <QObject>
#include <QTimer>
#include <QUrl>
#include <QVariant>

// Owns the voice-FX state. The input device is detected automatically (default
// source) unless one is pinned in Settings, and each source keeps its own
// preset and settings, like Suzune keeps them per output.
class Controller : public QObject {
    Q_OBJECT
    Q_PROPERTY(bool enabled READ enabled WRITE setEnabled NOTIFY stateChanged)
    Q_PROPERTY(QString preset READ preset NOTIFY stateChanged)
    Q_PROPERTY(bool modified READ modified NOTIFY stateChanged)
    Q_PROPERTY(bool muted READ muted WRITE setMuted NOTIFY valuesChanged)
    // All effect values at once: {gainDb, agc, agcDb, nr, nrAmount, pitch, gate, gateDb,
    // deess, deessDb, comp, compDb, compRatio, compAtk, compRel, limiter, limiterDb}.
    // QML binds eq.fx.gainDb etc.; setFx() is the only way to change one.
    Q_PROPERTY(QVariantMap fx READ fxMap NOTIFY valuesChanged)
    Q_PROPERTY(QStringList presets READ presets NOTIFY presetsChanged)
    Q_PROPERTY(QStringList pinned READ pinned NOTIFY presetsChanged)
    Q_PROPERTY(QVariantList devices READ devices NOTIFY devicesChanged) // sources
    Q_PROPERTY(QString source READ source WRITE setSource NOTIFY stateChanged) // "" = automatic
    Q_PROPERTY(QString deviceLabel READ deviceLabel NOTIFY stateChanged)
    Q_PROPERTY(QString deviceKind READ deviceKind NOTIFY stateChanged)
    Q_PROPERTY(QString backend READ backendName NOTIFY stateChanged)
    Q_PROPERTY(bool showInternalDevices READ showInternalDevices WRITE setShowInternalDevices NOTIFY devicesChanged)
    Q_PROPERTY(bool canUndo READ canUndo NOTIFY historyChanged)
    Q_PROPERTY(bool canRedo READ canRedo NOTIFY historyChanged)

public:
    // live = false: CLI without a running instance; edits only the stored state.
    explicit Controller(bool live, QObject *parent = nullptr);
    ~Controller() override;

    bool enabled() const { return enabled_; }
    Q_INVOKABLE void setEnabled(bool on);
    QString preset() const { return preset_; }
    bool modified() const { return modified_; }
    QVariantMap fxMap() const;
    QStringList presets() const;
    QVariantList devices() const { return devices_; }
    const Fx &current() const { return cur_; }
    QString source() const;
    void setSource(const QString &name);
    QString deviceKey() const { return device_.value("key").toString(); }
    QString deviceSource() const { return device_.value("source").toString(); }
    QString deviceLabel() const { return device_.value("label").toString(); }
    QString deviceKind() const { return device_.value("kind").toString(); }
    QString backendName() const { return backend_->name(); }
    bool showInternalDevices() const;
    void setShowInternalDevices(bool on);
    bool live() const { return live_; }
    void sourcesChanged(); // a source, card or the default changed: check soon
    void setExcluded(const QStringList &apps); // these bypass the FX

    bool canUndo() const { return !undo_.isEmpty(); }
    bool canRedo() const { return !redo_.isEmpty(); }
    Q_INVOKABLE int lowerInputVolume(); // by 12 dB; the new percent, 0 = could not
    Q_INVOKABLE bool undo();
    Q_INVOKABLE bool redo();
    Q_INVOKABLE bool neverUsed() const; // the FX was never turned on: time for the guide
    bool muted() const { return muted_; }
    Q_INVOKABLE void setMuted(bool on); // toggle FX mute

    void setSound(const Fx &f); // all effects at once, one undo step
    Q_INVOKABLE bool setFx(const QString &key, const QVariant &value);
    Q_INVOKABLE QVariantMap presetFx(const QString &name) const; // values as saved (defaults if none)
    Q_INVOKABLE bool loadPreset(const QString &name);
    Q_INVOKABLE bool savePreset(const QString &name);
    Q_INVOKABLE bool deletePreset(const QString &name);
    Q_INVOKABLE bool renamePreset(const QString &from, const QString &to); // false: bad name, or taken
    Q_INVOKABLE bool isBuiltin(const QString &name) const;
    Q_INVOKABLE QString presetTitle(const QString &name) const; // to show: built-in ones are translated
    Q_INVOKABLE QString presetHint(const QString &name, bool translated = true) const;
    Q_INVOKABLE bool setPresetNote(const QString &name, const QString &note); // user presets
    Q_INVOKABLE void setPinned(const QString &name, bool pinned);
    QStringList pinned() const;
    Q_INVOKABLE bool importFile(const QUrl &url);
    Q_INVOKABLE bool exportFile(const QUrl &url) const;
    Q_INVOKABLE bool backup(const QUrl &url) const;
    Q_INVOKABLE bool restoreBackup(const QUrl &url);
    // CLI/D-Bus text replies.
    Q_INVOKABLE QString status() const;
    Q_INVOKABLE QString config() const;
    Q_INVOKABLE QString devicesText() const;
    static QString beforeRestore(); // the settings as they were, in a backup file
    Q_INVOKABLE bool takeRestored(); // true once after a restore

signals:
    void stateChanged();
    void valuesChanged();
    void presetsChanged();
    void devicesChanged();
    void historyChanged();

private:
    Fx dsp() const;
    void touched();
    void changed();
    void saveState() const;
    void loadState();
    void poll();
    bool startFx();
    void revive();
    void refreshDevices();
    void setDevice(const QVariantMap &dev);
    void keepVolume();
    QVariantMap findDevice(const QString &name) const;
    QString wantedSource() const;

    struct Snapshot { Fx sound; QString preset; bool modified; };
    Snapshot snapshot() const { return {cur_, preset_, modified_}; }
    void settle();
    void checkpoint();
    void restore(const Snapshot &s);
    void resetHistory();

    std::unique_ptr<Backend> backend_;
    Fx cur_;
    bool muted_ = false;
    QString preset_ = "Natural";
    QVariantMap device_; // key, source, label, kind
    bool live_, enabled_ = false, modified_ = false;
    QVariantList devices_;
    QHash<QString, double> volumes_; // percent, by device key
    QString volumeKey_; // the port keepVolume() saw last
    QTimer debounce_, poll_, burst_, calm_, volumeSettle_, volumeHold_;
    int tries_ = 0;
    QList<Snapshot> undo_, redo_;
    Snapshot settled_;
};
