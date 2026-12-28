#include "controller.h"
#include <QCoreApplication>
#include "pulse.h"
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>
#include <QSettings>
#include <QStandardPaths>
#include <algorithm>

// Built-in voice presets. Values map onto the Fx fields; see fxFromMap().
struct Builtin { const char *name; const char *hint; Fx fx; };
static const QList<Builtin> kBuiltins = {
    {"Natural", "No change: the voice as it is", {}},
    {"Clean Voice", "Hiss and hum down, voice forward", {.gainDb = 0, .agc = false, .agcDb = -20, .noiseReduction = true, .nrAmount = 0.45, .gate = true, .gateDb = -52, .deesser = false, .deessDb = -30, .compressor = true, .compDb = -24, .compRatio = 3, .compAttackMs = 15, .compReleaseMs = 180, .limiter = true, .limiterDb = -1}},
    {"Mengajar", "Clear for teaching: steady, low noise, easy to hear", {.agc = true, .agcDb = -18, .noiseReduction = true, .nrAmount = 0.55, .gate = true, .gateDb = -50, .deesser = true, .deessDb = -28, .compressor = true, .compDb = -22, .compRatio = 3.5, .compAttackMs = 12, .compReleaseMs = 180, .limiter = true, .limiterDb = -1}},
    {"Rapat", "Meeting/call: natural, denoised, stable level", {.agc = true, .agcDb = -19, .noiseReduction = true, .nrAmount = 0.50, .gate = true, .gateDb = -50, .deesser = false, .deessDb = -30, .compressor = true, .compDb = -22, .compRatio = 3, .compAttackMs = 15, .compReleaseMs = 180, .limiter = true, .limiterDb = -1}},
    {"Rekaman", "Recording: clean detail, gentle control", {.noiseReduction = true, .nrAmount = 0.35, .gate = true, .gateDb = -56, .deesser = true, .deessDb = -28, .compressor = true, .compDb = -24, .compRatio = 2.5, .compAttackMs = 18, .compReleaseMs = 220, .limiter = true, .limiterDb = -1}},
    {"Podcast", "Broadcast voice: denoised, even, close", {.agc = true, .agcDb = -18, .noiseReduction = true, .nrAmount = 0.60, .gate = true, .gateDb = -48, .deesser = true, .deessDb = -28, .compressor = true, .compDb = -22, .compRatio = 4, .compAttackMs = 12, .compReleaseMs = 160, .limiter = true, .limiterDb = -1}},
    {"Gaming", "Chat voice: gated, present, never clipping", {.noiseReduction = true, .nrAmount = 0.30, .gate = true, .gateDb = -48, .compressor = true, .compDb = -20, .compRatio = 3, .compAttackMs = 10, .compReleaseMs = 140, .limiter = true, .limiterDb = -1}},
    {"Quiet Room", "For noisy rooms: strongest cleanup first", {.noiseReduction = true, .nrAmount = 0.75, .gate = true, .gateDb = -45, .compressor = true, .compDb = -24, .compRatio = 3, .compAttackMs = 12, .compReleaseMs = 180, .limiter = true, .limiterDb = -1}},
    {"Loud & Clear", "Whisper to shout stays even", {.agc = true, .agcDb = -18, .noiseReduction = true, .nrAmount = 0.25, .gate = true, .gateDb = -54, .compressor = true, .compDb = -20, .compRatio = 3.5, .compAttackMs = 10, .compReleaseMs = 160, .limiter = true, .limiterDb = -1}},
    {"Soft & Warm", "Gentle glue for soft-spoken moments", {.noiseReduction = true, .nrAmount = 0.20, .gate = true, .gateDb = -58, .compressor = true, .compDb = -28, .compRatio = 2, .compAttackMs = 25, .compReleaseMs = 250, .limiter = true, .limiterDb = -2}},
};

static QString presetDir()
{
    return QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) + "/presets";
}

static bool usableName(const QString &name)
{
    return !name.isEmpty() && !name.contains('/') && !name.startsWith('.');
}

static bool save(const QString &path, const QByteArray &data)
{
    QSaveFile f(path);
    return f.open(QIODevice::WriteOnly) && f.write(data) == data.size() && f.commit();
}

// The QVariantMap <-> Fx mapping; keys are the QML/CLI names.
static QVariantMap fxToMap(const Fx &f)
{
    return {{"gainDb", f.gainDb}, {"agc", f.agc}, {"agcDb", f.agcDb},
            {"nr", f.noiseReduction}, {"nrAmount", f.nrAmount},
            {"gate", f.gate}, {"gateDb", f.gateDb},
            {"deess", f.deesser}, {"deessDb", f.deessDb},
            {"comp", f.compressor}, {"compDb", f.compDb}, {"compRatio", f.compRatio},
            {"compAtk", f.compAttackMs}, {"compRel", f.compReleaseMs},
            {"limiter", f.limiter}, {"limiterDb", f.limiterDb},
            {"mute", f.mute}};
}

static Fx fxFromMap(const QVariantMap &m)
{
    Fx f;
    auto d = [&](const char *k, double v) { return m.value(k, v).toDouble(); };
    auto b = [&](const char *k, bool v) { return m.value(k, v).toBool(); };
    f.gainDb = d("gainDb", f.gainDb); f.agc = b("agc", f.agc); f.agcDb = d("agcDb", f.agcDb);
    f.noiseReduction = b("nr", f.noiseReduction); f.nrAmount = d("nrAmount", f.nrAmount);
    f.gate = b("gate", f.gate); f.gateDb = d("gateDb", f.gateDb);
    f.deesser = b("deess", f.deesser); f.deessDb = d("deessDb", f.deessDb);
    f.compressor = b("comp", f.compressor); f.compDb = d("compDb", f.compDb);
    f.compRatio = d("compRatio", f.compRatio); f.compAttackMs = d("compAtk", f.compAttackMs);
    f.compReleaseMs = d("compRel", f.compReleaseMs);
    f.limiter = b("limiter", f.limiter); f.limiterDb = d("limiterDb", f.limiterDb);
    f.mute = b("mute", f.mute);
    return f;
}

static const Builtin *builtin(const QString &name)
{
    for (const auto &b : kBuiltins)
        if (name == b.name) return &b;
    return nullptr;
}

static QVariantMap readPreset(const QString &name, bool &ok)
{
    ok = false;
    QFile f(presetDir() + "/" + name + ".json");
    if (!f.open(QIODevice::ReadOnly)) return {};
    const auto o = QJsonDocument::fromJson(f.readAll()).object();
    if (!o.contains("fx")) return {};
    ok = true;
    return o.toVariantMap();
}

Controller::Controller(bool live, QObject *parent)
    : QObject(parent), backend_(makeBackend()), live_(live)
{
    backend_->setOutputPeakCallback([this](double p) { setOutputPeak(p); });
    burst_.setSingleShot(true);
    burst_.setInterval(700);
    connect(&burst_, &QTimer::timeout, this, [this] { settled_ = snapshot(); });

    QDir().mkpath(presetDir());
    refreshDevices();
    QVariantMap dev = findDevice(wantedSource());
    if (dev.isEmpty() && !devices_.isEmpty()) dev = devices_.first().toMap();
    if (!dev.isEmpty()) setDevice(dev);

    if (!live_) {
        enabled_ = QSettings().value("enabled").toBool();
        return;
    }

    debounce_.setSingleShot(true);
    debounce_.setInterval(10);
    connect(&debounce_, &QTimer::timeout, this, [this] { if (enabled_) backend_->update(dsp()); });

    poll_.setSingleShot(false);
    poll_.setInterval(2000);
    debounce_sources_.setSingleShot(true);
    debounce_sources_.setInterval(250);
    connect(&Pulse::get(), &Pulse::sourcesChanged, this, [this] {
        debounce_sources_.start();
        poll_.start(); // pull up sources and the default soon
    });
    connect(&debounce_sources_, &QTimer::timeout, this, [this] { poll(); });
    connect(&Pulse::get(), &Pulse::sourceOutputsChanged, this, [this](bool) {
        // New recorder apps get routed (or let go) without waiting for a change.
        if (enabled_) backend_->setExcluded(QSettings().value("excluded").toStringList());
    });
    setExcluded(QSettings().value("excluded").toStringList());
    connect(&poll_, &QTimer::timeout, this, &Controller::poll);
    poll_.start();

    calm_.setSingleShot(true);
    calm_.setInterval(30000);
    connect(&calm_, &QTimer::timeout, this, [this] { tries_ = 0; });

    enabled_ = QSettings().value("enabled").toBool();
    revive();
}

Controller::~Controller() = default;

static QString displayLabel(QString label, const QString &name)
{
    if (name == QStringLiteral("koemori_capture")) return QStringLiteral("Koemori Capture");
    if (name == QStringLiteral("koemori_mic")) return QStringLiteral("Koemori Purevoice");
    if (label.isEmpty()) label = name;
    if (label == name && (label.contains('_') || label.contains('-'))) {
        for (QChar &c : label) if (c == '_' || c == '-') c = ' ';
        bool cap = true;
        for (int i = 0; i < label.size(); ++i) {
            if (label[i].isSpace()) { cap = true; continue; }
            if (cap) { label[i] = label[i].toUpper(); cap = false; }
        }
    }
    return label;
}

bool Controller::showInternalDevices() const
{
    return QSettings().value("showKoemoriDevices", false).toBool();
}

void Controller::setShowInternalDevices(bool on)
{
    if (on == showInternalDevices()) return;
    QSettings().setValue("showKoemoriDevices", on);
    refreshDevices();
    emit devicesChanged();
}

void Controller::refreshDevices()
{
    const bool showInternal = showInternalDevices();
    QVariantList l;
    for (const SourceInfo &s : Pulse::get().sources()) {
        const QString node = s.nodeName();
        const bool internal = s.name.startsWith(QStringLiteral("koemori")) || node.startsWith(QStringLiteral("koemori"));
        // Always hide our own virtual output source from the selectable input list;
        // it's the FX output, not a microphone to record from.
        if (s.name == QString::fromLatin1(kFx)) continue;
        if (!showInternal && internal) continue;
        QString kind = "Input";
        if (s.props["device.bus"] == "bluetooth" || s.props["device.api"] == "bluez5") kind = "Bluetooth";
        else if (s.props["device.bus"] == "usb") kind = "USB";
        const QString label = displayLabel(s.description.isEmpty() ? s.name : s.description, s.name);
        l << QVariantMap{{"key", s.name}, {"source", s.name}, {"node", node},
                         {"label", label}, {"kind", kind}};
    }
    if (l != devices_) {
        devices_ = l;
        emit devicesChanged();
    }
}

QString Controller::wantedSource() const
{
    const QString chosen = QSettings().value("source").toString(); // manual choice in Settings
    if (!chosen.isEmpty() && !findDevice(chosen).isEmpty()) return chosen;
    return Pulse::get().defaultSource(); // "" in settings = follow the default
}

QString Controller::source() const { return QSettings().value("source").toString(); }
void Controller::setSource(const QString &name)
{
    if (name == source()) return;
    QSettings().setValue("source", name);
    checkpoint();
    refreshDevices();
    setDevice(findDevice(wantedSource()));
    emit stateChanged();
}

void Controller::sourcesChanged()
{
    debounce_sources_.start();
}

void Controller::setDevice(const QVariantMap &dev)
{
    if (dev == device_) return;
    saveSourceState(device_.value("key").toString());
    device_ = dev;
    loadSourceState(dev.value("key").toString());
    if (enabled_ && live_) {
        if (!startFx()) revive();
    }
    emit stateChanged();
    emit valuesChanged();
}

QVariantMap Controller::findDevice(const QString &name) const
{
    for (const auto &d : devices_)
        if (d.toMap()["key"] == name || d.toMap()["source"] == name) return d.toMap();
    return {};
}

QString Controller::nodeName(const QVariantMap &dev) const
{
    const QString n = dev.value("node").toString();
    return n.isEmpty() ? dev.value("source").toString() : n;
}

void Controller::saveSourceState(const QString &key) const
{
    if (key.isEmpty() || !live_) return;
    QSettings s;
    s.beginGroup("sources/" + key);
    s.setValue("preset", preset_);
    s.setValue("fx", fxToMap(cur_));
    s.endGroup();
}

void Controller::loadSourceState(const QString &key)
{
    QSettings s;
    s.beginGroup("sources/" + key);
    const QString p = s.value("preset").toString();
    const QVariantMap m = s.value("fx").toMap();
    s.endGroup();
    QVariantMap pm;
    if (!p.isEmpty()) {
        if (const Builtin *b = builtin(p)) pm = {{"fx", fxToMap(b->fx)}};
        else { bool ok = false; pm = readPreset(p, ok); }
    }
    if (!p.isEmpty() && !pm.isEmpty()) {
        preset_ = p;
        cur_ = fxFromMap(pm.value("fx").toMap());
        modified_ = !m.isEmpty() && fxToMap(cur_) != m;
        if (!m.isEmpty()) { cur_ = fxFromMap(m); modified_ = true; } // per-source tweaks win
        return;
    }
    if (!m.isEmpty()) { cur_ = fxFromMap(m); preset_ = "Natural"; modified_ = true; return; }
    preset_ = "Natural";
    cur_ = fxFromMap({});
    modified_ = false;
}

void Controller::poll()
{
    refreshDevices();
    const QString want = wantedSource();
    const QString cur = device_.value("key").toString();
    if (want != cur) {
        QVariantMap dev = findDevice(want);
        if (dev.isEmpty() && !devices_.isEmpty()) dev = devices_.first().toMap();
        if (!dev.isEmpty()) setDevice(dev);
    }
    if (enabled_ && live_ && !backend_->running()) revive();
}

void Controller::revive()
{
    if (!enabled_ || !live_ || device_.isEmpty()) return;
    if (tries_ < 5) { // sound server may still be starting (login)
        if (startFx()) { tries_ = 0; calm_.start(); }
        else { ++tries_; QTimer::singleShot(1500, this, &Controller::revive); }
    }
}

bool Controller::startFx()
{
    if (device_.isEmpty()) return false;
    const QString src = nodeName(device_);
    if (src.isEmpty()) return false;
    return backend_->start(dsp(), src);
}

void Controller::settingChanged()
{
    saveState();
    emit stateChanged();
}

void Controller::touched()
{
    modified_ = true;
    settle();
    emit stateChanged();
}

void Controller::saveState() const
{
    QSettings s;
    s.setValue("enabled", enabled_);
    s.setValue("preset", preset_);
    s.setValue("fx", fxToMap(cur_));
    s.setValue("source", source());
}

void Controller::setEnabled(bool on)
{
    if (on == enabled_) return;
    checkpoint();
    enabled_ = on;
    if (on) {
        if (!startFx()) revive();
    } else {
        backend_->stop();
    }
    settingChanged();
}

bool Controller::muted() const { return cur_.mute; }

void Controller::setMuted(bool on)
{
    if (on == cur_.mute) return;
    QVariantMap m = fxToMap(cur_);
    m["mute"] = on;
    cur_ = fxFromMap(m);
    touched();
    if (enabled_ && live_) debounce_.start();
    emit valuesChanged();
    settingChanged();
}

QVariantMap Controller::fxMap() const { return fxToMap(cur_); }

bool Controller::setFx(const QString &key, const QVariant &value)
{
    QVariantMap m = fxToMap(cur_);
    if (!m.contains(key)) return false;
    m[key] = value;
    cur_ = fxFromMap(m);
    touched();
    if (enabled_ && live_) debounce_.start();
    emit valuesChanged();
    return true;
}

void Controller::settle() { burst_.start(); }
void Controller::checkpoint() { settled_ = snapshot(); }
void Controller::resetHistory() { undo_.clear(); redo_.clear(); emit historyChanged(); }

void Controller::restore(const Snapshot &s)
{
    cur_ = s.sound;
    preset_ = s.preset;
    modified_ = s.modified;
    if (enabled_ && live_) backend_->update(dsp());
    emit stateChanged();
    emit valuesChanged();
    emit presetsChanged();
}

bool Controller::undo()
{
    if (undo_.isEmpty()) return false;
    redo_ << snapshot();
    restore(undo_.takeLast());
    emit historyChanged();
    return true;
}

bool Controller::redo()
{
    if (redo_.isEmpty()) return false;
    undo_ << snapshot();
    restore(redo_.takeLast());
    emit historyChanged();
    return true;
}

bool Controller::neverUsed() const { return !QSettings().value("enabledEver").toBool(); }

QStringList Controller::presets() const
{
    QStringList l;
    for (const auto &b : kBuiltins) l << b.name;
    QDir d(presetDir());
    for (const QFileInfo &f : d.entryInfoList({"*.json"}, QDir::Files, QDir::Name))
        if (!l.contains(f.completeBaseName())) l << f.completeBaseName();
    return l;
}

QVariantMap Controller::presetFx(const QString &name) const
{
    if (const Builtin *b = builtin(name)) return fxToMap(b->fx);
    bool ok = false;
    const QVariantMap m = readPreset(name, ok);
    return ok ? fxToMap(fxFromMap(m.value("fx").toMap())) : fxToMap(Fx{});
}

bool Controller::loadPreset(const QString &name)
{
    Fx f;
    if (const Builtin *b = builtin(name)) f = b->fx;
    else {
        bool ok = false;
        const QVariantMap m = readPreset(name, ok);
        if (!ok) return false;
        f = fxFromMap(m.value("fx").toMap());
    }
    checkpoint();
    undo_ << settled_; // the preset switch itself is undoable
    redo_.clear();
    cur_ = f;
    preset_ = name;
    modified_ = false;
    settled_ = snapshot();
    if (enabled_ && live_) backend_->update(dsp());
    emit stateChanged();
    emit valuesChanged();
    emit historyChanged();
    return true;
}

bool Controller::savePreset(const QString &name)
{
    if (!usableName(name) || builtin(name)) return false;
    const QJsonObject o{{"name", name}, {"fx", QJsonObject::fromVariantMap(fxToMap(cur_))}};
    // Keep an existing note when re-saving under the same name.
    bool ok = false;
    if (const QVariantMap old = readPreset(name, ok); ok && old.contains("note")) {
        QJsonObject keep = QJsonObject::fromVariantMap(old);
        keep.insert("fx", QJsonObject::fromVariantMap(fxToMap(cur_)));
        return save(presetDir() + "/" + name + ".json", QJsonDocument(keep).toJson());
    }
    return save(presetDir() + "/" + name + ".json", QJsonDocument(o).toJson());
}

bool Controller::deletePreset(const QString &name)
{
    if (builtin(name) || !usableName(name)) return false;
    QFile::remove(presetDir() + "/" + name + ".json");
    emit presetsChanged();
    return true;
}

bool Controller::renamePreset(const QString &from, const QString &to)
{
    if (!usableName(to) || builtin(to) || builtin(from) || presets().contains(to) && to != from) return false;
    if (to.size() > 60) return false;
    bool ok = false;
    QVariantMap m = readPreset(from, ok);
    if (!ok) return false;
    m["name"] = to;
    QFile::remove(presetDir() + "/" + from + ".json");
    if (!save(presetDir() + "/" + to + ".json", QJsonDocument(QJsonObject::fromVariantMap(m)).toJson())) return false;
    if (preset_ == from) { preset_ = to; saveState(); }
    emit presetsChanged();
    emit stateChanged();
    return true;
}

bool Controller::isBuiltin(const QString &name) const { return builtin(name) != nullptr; }

QString Controller::presetHint(const QString &name, bool) const
{
    if (const Builtin *b = builtin(name)) return QString::fromUtf8(b->hint);
    bool ok = false;
    const QVariantMap m = readPreset(name, ok);
    return ok ? m.value("note").toString() : QString();
}

bool Controller::setPresetNote(const QString &name, const QString &note)
{
    if (builtin(name) || !usableName(name)) return false;
    bool ok = false;
    QVariantMap m = readPreset(name, ok);
    if (!ok) return false;
    QString n = note.trimmed();
    if (n.size() > 120) n = n.left(120);
    m["note"] = n;
    const bool saved = save(presetDir() + "/" + name + ".json", QJsonDocument(QJsonObject::fromVariantMap(m)).toJson());
    if (saved) emit presetsChanged();
    return saved;
}

void Controller::setPinned(const QString &name, bool pin)
{
    QStringList p = pinned();
    p.removeAll(name);
    if (pin) p << name;
    QSettings().setValue("pinned", p);
    emit presetsChanged();
}

QStringList Controller::pinned() const { return QSettings().value("pinned").toStringList(); }

bool Controller::importFile(const QUrl &url)
{
    QFile f(url.toLocalFile());
    if (!f.open(QIODevice::ReadOnly)) return false;
    const auto o = QJsonDocument::fromJson(f.readAll()).object();
    const QVariantMap m = o.value("fx").toObject().toVariantMap();
    if (m.isEmpty()) return false;
    cur_ = fxFromMap(m);
    preset_ = o.value("name").toString().isEmpty() ? "Imported" : o["name"].toString();
    modified_ = true;
    touched();
    if (enabled_ && live_) backend_->update(dsp());
    emit valuesChanged();
    return true;
}

bool Controller::exportFile(const QUrl &url) const
{
    const QJsonObject o{{"name", preset_}, {"fx", QJsonObject::fromVariantMap(fxToMap(cur_))}};
    QFile f(url.toLocalFile());
    return f.open(QIODevice::WriteOnly) && f.write(QJsonDocument(o).toJson()) > 0;
}

bool Controller::backup(const QUrl &url) const
{
    // One JSON file: settings + every user preset.
    QJsonObject presets;
    QDir d(presetDir());
    for (const QFileInfo &fi : d.entryInfoList({"*.json"}, QDir::Files)) {
        QFile f(fi.absoluteFilePath());
        if (f.open(QIODevice::ReadOnly)) presets[fi.completeBaseName()] = QJsonDocument::fromJson(f.readAll()).object();
    }
    const QJsonObject o{{"app", "koemori"}, {"version", 1}, {"settings", QJsonObject::fromVariantMap(QSettings().value("").toMap())},
                        {"presets", presets}};
    QFile f(url.toLocalFile());
    return f.open(QIODevice::WriteOnly) && f.write(QJsonDocument(o).toJson()) > 0;
}

bool Controller::restoreBackup(const QUrl &url)
{
    QFile f(url.toLocalFile());
    if (!f.open(QIODevice::ReadOnly)) return false;
    const auto o = QJsonDocument::fromJson(f.readAll()).object();
    if (o.value("app").toString() != "koemori" || !o.contains("settings")) return false;
    // Presets first: a bad write must not half-restore.
    const auto ps = o["presets"].toObject();
    for (auto it = ps.begin(); it != ps.end(); ++it)
        if (usableName(it.key())) save(presetDir() + "/" + it.key() + ".json", QJsonDocument(it.value().toObject()).toJson());
    QSettings s;
    s.clear();
    for (auto it = o["settings"].toObject().begin(); it != o["settings"].toObject().end(); ++it) {
        if (it.key().contains('/')) continue; // only plain keys; groups are rebuilt below
        s.setValue(it.key(), it.value().toVariant());
    }
    // Groups (sources/...) arrive flattened with '/' — write them too.
    for (auto it = o["settings"].toObject().begin(); it != o["settings"].toObject().end(); ++it)
        if (it.key().contains('/')) s.setValue(it.key(), it.value().toVariant());
    restored_ = true;
    return true;
}

QString Controller::beforeRestore() { return QCoreApplication::applicationFilePath(); }

bool Controller::takeRestored()
{
    const bool r = restored_;
    restored_ = false;
    return r;
}

void Controller::setExcluded(const QStringList &apps)
{
    QSettings().setValue("excluded", apps);
    if (enabled_ && live_) backend_->setExcluded(apps);
}

QString Controller::status() const
{
    return QStringLiteral("%1\nSource: %2\nPreset: %3%4\nBackend: %5")
        .arg(enabled_ ? "on" : "off", deviceLabel().isEmpty() ? "(none)" : deviceLabel(), preset_,
             modified_ ? " (modified)" : QString(), backend_->name());
}

QString Controller::config() const
{
    QStringList l;
    const QVariantMap m = fxToMap(cur_);
    for (auto it = m.begin(); it != m.end(); ++it)
        l << QStringLiteral("%1 = %2").arg(it.key(), it.value().toString());
    l << QStringLiteral("source = %1").arg(source().isEmpty() ? QStringLiteral("(automatic)") : source());
    return l.join('\n');
}

QString Controller::devicesText() const
{
    QStringList l{QStringLiteral("SOURCE\tKIND\tSELECTED")};
    for (const auto &d : devices_) {
        const QVariantMap m = d.toMap();
        l << QStringLiteral("%1\t%2\t%3").arg(m["key"].toString(), m["kind"].toString(),
                                            m["key"] == device_.value("key") ? "*" : QString());
    }
    return l.join('\n');
}
