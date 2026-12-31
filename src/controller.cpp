#include "controller.h"
#include <QCoreApplication>
#include "pulse.h"
#include "shell.h"
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QJsonDocument>
#include <QJsonObject>
#include <QSaveFile>
#include <QRegularExpression>
#include <QSettings>
#include <QStandardPaths>
#include <algorithm>
#include <cmath>

// Built-in voice presets. Values map onto the Fx fields; see fxFromMap().
struct Builtin { const char *name; const char *hint; Fx fx; };
static const QList<Builtin> kBuiltins = {
    {QT_TRANSLATE_NOOP("Controller", "Natural"), QT_TRANSLATE_NOOP("Controller", "No change: the voice as it is"), {}},
    {QT_TRANSLATE_NOOP("Controller", "Clean Voice"), QT_TRANSLATE_NOOP("Controller", "Hiss and hum down, voice forward"), {.gainDb = 0, .agc = false, .agcDb = -20, .noiseReduction = true, .nrAmount = 0.45, .gate = true, .gateDb = -52, .deesser = false, .deessDb = -30, .compressor = true, .compDb = -24, .compRatio = 3, .compAttackMs = 15, .compReleaseMs = 180, .limiter = true, .limiterDb = -1}},
    {QT_TRANSLATE_NOOP("Controller", "Teaching"), QT_TRANSLATE_NOOP("Controller", "Clear for teaching: steady, low noise, easy to hear"), {.agc = true, .agcDb = -18, .noiseReduction = true, .nrAmount = 0.55, .gate = true, .gateDb = -50, .deesser = true, .deessDb = -28, .compressor = true, .compDb = -22, .compRatio = 3.5, .compAttackMs = 12, .compReleaseMs = 180, .limiter = true, .limiterDb = -1}},
    {QT_TRANSLATE_NOOP("Controller", "Meeting"), QT_TRANSLATE_NOOP("Controller", "Meeting/call: natural, denoised, stable level"), {.agc = true, .agcDb = -19, .noiseReduction = true, .nrAmount = 0.50, .gate = true, .gateDb = -50, .deesser = false, .deessDb = -30, .compressor = true, .compDb = -22, .compRatio = 3, .compAttackMs = 15, .compReleaseMs = 180, .limiter = true, .limiterDb = -1}},
    {QT_TRANSLATE_NOOP("Controller", "Recording"), QT_TRANSLATE_NOOP("Controller", "Recording: clean detail, gentle control"), {.noiseReduction = true, .nrAmount = 0.35, .gate = true, .gateDb = -56, .deesser = true, .deessDb = -28, .compressor = true, .compDb = -24, .compRatio = 2.5, .compAttackMs = 18, .compReleaseMs = 220, .limiter = true, .limiterDb = -1}},
    {QT_TRANSLATE_NOOP("Controller", "Podcast"), QT_TRANSLATE_NOOP("Controller", "Broadcast voice: denoised, even, close"), {.agc = true, .agcDb = -18, .noiseReduction = true, .nrAmount = 0.60, .gate = true, .gateDb = -48, .deesser = true, .deessDb = -28, .compressor = true, .compDb = -22, .compRatio = 4, .compAttackMs = 12, .compReleaseMs = 160, .limiter = true, .limiterDb = -1}},
    {QT_TRANSLATE_NOOP("Controller", "Gaming"), QT_TRANSLATE_NOOP("Controller", "Chat voice: gated, present, never clipping"), {.noiseReduction = true, .nrAmount = 0.30, .gate = true, .gateDb = -48, .compressor = true, .compDb = -20, .compRatio = 3, .compAttackMs = 10, .compReleaseMs = 140, .limiter = true, .limiterDb = -1}},
    {QT_TRANSLATE_NOOP("Controller", "Quiet Room"), QT_TRANSLATE_NOOP("Controller", "For noisy rooms: strongest cleanup first"), {.noiseReduction = true, .nrAmount = 0.75, .gate = true, .gateDb = -45, .compressor = true, .compDb = -24, .compRatio = 3, .compAttackMs = 12, .compReleaseMs = 180, .limiter = true, .limiterDb = -1}},
    {QT_TRANSLATE_NOOP("Controller", "Loud & Clear"), QT_TRANSLATE_NOOP("Controller", "Whisper to shout stays even"), {.agc = true, .agcDb = -18, .noiseReduction = true, .nrAmount = 0.25, .gate = true, .gateDb = -54, .compressor = true, .compDb = -20, .compRatio = 3.5, .compAttackMs = 10, .compReleaseMs = 160, .limiter = true, .limiterDb = -1}},
    {QT_TRANSLATE_NOOP("Controller", "Soft & Warm"), QT_TRANSLATE_NOOP("Controller", "Gentle glue for soft-spoken moments"), {.noiseReduction = true, .nrAmount = 0.20, .gate = true, .gateDb = -58, .compressor = true, .compDb = -28, .compRatio = 2, .compAttackMs = 25, .compReleaseMs = 250, .limiter = true, .limiterDb = -2}},
    {QT_TRANSLATE_NOOP("Controller", "Deep Voice"), QT_TRANSLATE_NOOP("Controller", "Voice changer: lower and bigger"), {.noiseReduction = true, .nrAmount = 0.45, .pitch = -4, .gate = true, .gateDb = -50, .limiter = true, .limiterDb = -1}},
    {QT_TRANSLATE_NOOP("Controller", "High Voice"), QT_TRANSLATE_NOOP("Controller", "Voice changer: higher and lighter"), {.noiseReduction = true, .nrAmount = 0.45, .pitch = 4, .gate = true, .gateDb = -50, .limiter = true, .limiterDb = -1}},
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

// The QVariantMap <-> Fx mapping; keys are the QML/CLI names. Mute is not in it: it
// belongs to the moment, and no preset, undo or other input may open a muted mic.
static QVariantMap fxToMap(const Fx &f)
{
    return {{"gainDb", f.gainDb}, {"agc", f.agc}, {"agcDb", f.agcDb},
            {"nr", f.noiseReduction}, {"nrAmount", f.nrAmount}, {"pitch", f.pitch},
            {"gate", f.gate}, {"gateDb", f.gateDb},
            {"deess", f.deesser}, {"deessDb", f.deessDb},
            {"comp", f.compressor}, {"compDb", f.compDb}, {"compRatio", f.compRatio},
            {"compAtk", f.compAttackMs}, {"compRel", f.compReleaseMs},
            {"limiter", f.limiter}, {"limiterDb", f.limiterDb}};
}

static Fx fxFromMap(const QVariantMap &m)
{
    Fx f;
    // Files and the CLI can hold anything; same limits as the plugin's ports.
    auto d = [&](const char *k, double v, double lo, double hi) {
        bool ok = false;
        const double x = m.value(k, v).toDouble(&ok);
        return ok && std::isfinite(x) ? std::clamp(x, lo, hi) : v;
    };
    auto b = [&](const char *k, bool v) { return m.value(k, v).toBool(); };
    f.gainDb = d("gainDb", f.gainDb, -24, 24); f.agc = b("agc", f.agc); f.agcDb = d("agcDb", f.agcDb, -50, -6);
    f.noiseReduction = b("nr", f.noiseReduction); f.nrAmount = d("nrAmount", f.nrAmount, 0, 1);
    f.pitch = d("pitch", f.pitch, -12, 12);
    f.gate = b("gate", f.gate); f.gateDb = d("gateDb", f.gateDb, -90, -20);
    f.deesser = b("deess", f.deesser); f.deessDb = d("deessDb", f.deessDb, -60, -10);
    f.compressor = b("comp", f.compressor); f.compDb = d("compDb", f.compDb, -60, 0);
    f.compRatio = d("compRatio", f.compRatio, 1, 20); f.compAttackMs = d("compAtk", f.compAttackMs, 1, 200);
    f.compReleaseMs = d("compRel", f.compReleaseMs, 10, 1000);
    f.limiter = b("limiter", f.limiter); f.limiterDb = d("limiterDb", f.limiterDb, -12, 0);
    return f;
}

static const Builtin *builtin(const QString &name)
{
    for (const auto &b : kBuiltins)
        if (name == b.name) return &b;
    return nullptr;
}

// Up to 0.2.2 three built-in presets had Indonesian names in every language.
static QString currentName(const QString &name)
{
    static const QHash<QString, QString> renamed{{"Mengajar", "Teaching"}, {"Rapat", "Meeting"}, {"Rekaman", "Recording"}};
    return QFile::exists(presetDir() + "/" + name + ".json") ? name : renamed.value(name, name);
}

static QVariantMap readPreset(const QString &name, bool &ok)
{
    ok = false;
    if (!usableName(name)) return {};
    QFile f(presetDir() + "/" + name + ".json");
    if (!f.open(QIODevice::ReadOnly)) return {};
    const auto o = QJsonDocument::fromJson(f.readAll()).object();
    if (!o.contains("fx")) return {};
    ok = true;
    return o.toVariantMap();
}

static QString groupOf(const QVariantMap &dev) { return "sources/" + dev.value("key").toString().replace('/', '_'); }
static QStringList excludedApps() { return QSettings().value("excluded").toStringList(); }

Controller::Controller(bool live, QObject *parent)
    : QObject(parent), backend_(makeBackend()), live_(live)
{
    // Edits closer together than this are one undo step (a drag, a scroll).
    burst_.setSingleShot(true);
    burst_.setInterval(700);
    connect(&burst_, &QTimer::timeout, this, [this] { settled_ = snapshot(); });

    QDir().mkpath(presetDir());
    refreshDevices();
    muted_ = QSettings().value("muted").toBool();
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

    // Follow inputs coming and going and the default changing. A burst of sound server
    // events is one check.
    poll_.setSingleShot(true);
    poll_.setInterval(20);
    connect(&poll_, &QTimer::timeout, this, &Controller::poll);
    connect(&Pulse::get(), &Pulse::sourcesChanged, this, &Controller::sourcesChanged);
    connect(&Pulse::get(), &Pulse::sourceOutputsChanged, this, [this] {
        if (enabled_) backend_->setExcluded(excludedApps()); // new recording apps get routed
    });
    backend_->setExcluded(excludedApps());

    calm_.setSingleShot(true);
    calm_.setInterval(30000);
    connect(&calm_, &QTimer::timeout, this, [this] { tries_ = 0; });

    volumeSettle_.setSingleShot(true);
    volumeSettle_.setInterval(1000);
    connect(&volumeSettle_, &QTimer::timeout, this, [this] {
        if (deviceKey() == volumeKey_) QSettings().setValue(groupOf(device_) + "/volume", volumes_.value(volumeKey_));
    });
    volumeHold_.setSingleShot(true);
    volumeHold_.setInterval(1500);
    keepVolume();

    enabled_ = QSettings().value("enabled").toBool();
    revive();
}

Controller::~Controller() = default; // backend dtor removes the virtual microphone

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
    volumes_.clear();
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
        QString label = displayLabel(s.description.isEmpty() ? s.name : s.description, s.name);
        if (!s.portDescription.isEmpty()) label = s.portDescription + " — " + label;
        const QString key = s.port.isEmpty() ? s.name : s.name + "#" + s.port;
        volumes_[key] = s.volume;
        l << QVariantMap{{"key", key}, {"source", s.name}, {"label", label}, {"kind", kind}};
    }
    if (l != devices_) {
        devices_ = l;
        emit devicesChanged();
    }
}

QString Controller::wantedSource() const
{
    const QString chosen = source(); // manual choice in Settings
    if (!chosen.isEmpty() && !findDevice(chosen).isEmpty()) return chosen;
    const QString def = Pulse::get().defaultSource();
    // Koemori itself as the default is fine for apps, but not an input for it.
    return def.isEmpty() || def == kFx ? deviceSource() : def;
}

QString Controller::source() const { return QSettings().value("source").toString(); }

void Controller::setSource(const QString &name)
{
    if (name == source()) return;
    QSettings().setValue("source", name);
    emit stateChanged();
    if (live_) poll();
    else if (const QVariantMap dev = findDevice(wantedSource()); !dev.isEmpty() && dev["key"] != device_["key"]) setDevice(dev);
}

void Controller::sourcesChanged()
{
    if (live_ && !poll_.isActive()) poll_.start();
}

void Controller::setDevice(const QVariantMap &dev)
{
    const bool other = dev["source"] != device_["source"];
    device_ = dev;
    loadState();
    resetHistory();
    emit valuesChanged();
    emit stateChanged();
    if (!live_ || !enabled_) return;
    if (other) startFx(); // poll() retries if it fails
    else debounce_.start(); // same input, other port (jack): only the sound changes
}

QVariantMap Controller::findDevice(const QString &name) const
{
    for (const auto &d : devices_)
        if (d.toMap()["key"] == name || d.toMap()["source"] == name) return d.toMap();
    return {};
}

// Every input keeps its own sound: saved on each change, so nothing depends on a clean exit.
void Controller::saveState() const
{
    if (device_.isEmpty()) return;
    QSettings s;
    s.beginGroup(groupOf(device_));
    s.setValue("label", device_["label"]);
    s.setValue("preset", preset_);
    s.setValue("modified", modified_);
    s.setValue("fx", fxToMap(cur_));
}

void Controller::loadState()
{
    QSettings s;
    QString group = groupOf(device_);
    // Up to 0.2.0 the built-in microphone and the jack shared one group: start from that.
    if (!s.contains(group + "/fx")) group = groupOf({{"key", device_["source"]}});
    s.beginGroup(group);
    preset_ = currentName(s.value("preset", "Natural").toString());
    modified_ = s.value("modified").toBool();
    cur_ = fxFromMap(s.value("fx").toMap());
}

void Controller::poll()
{
    refreshDevices();
    QVariantMap dev = findDevice(wantedSource());
    if (dev.isEmpty()) {
        // Our input vanished (Bluetooth off, USB unplugged): take the next one, if any.
        if (!device_.isEmpty()) qCDebug(lcKoemori).noquote() << "input gone:" << deviceSource();
        dev = findDevice(Pulse::get().defaultSource());
        if (dev.isEmpty() && !devices_.isEmpty()) dev = devices_.first().toMap();
        if (dev.isEmpty()) {
            backend_->stop();
            device_.clear();
            emit stateChanged();
            return;
        }
    }
    if (dev["key"] != device_["key"]) setDevice(dev);
    keepVolume();
    revive();
}

// The jack and the built-in microphone are one input with one volume: plugging a headset in
// or out carries it over, though what suits one distorts on the other. So each gets its own
// back. Other inputs don't need this: the sound server remembers theirs.
void Controller::keepVolume()
{
    const QString key = deviceKey();
    if (!key.contains('#') || !volumes_.contains(key)) return;
    if (key != volumeKey_) {
        volumeSettle_.stop(); // may hold the other one's volume
        // Not at launch: it may have been changed on purpose while we weren't running.
        if (!volumeKey_.isEmpty()) volumeHold_.start();
        volumeKey_ = key;
    }
    const QVariant saved = QSettings().value(groupOf(device_) + "/volume");
    if (!volumeHold_.isActive() || !saved.isValid()) volumeSettle_.start(); // the user's choice, once it rests
    else if (std::abs(volumes_[key] - saved.toDouble()) > 0.5) Pulse::get().setSourceVolume(deviceSource(), saved.toDouble());
}

// On, but not running: the sound server restarted, or the filter process died. Gives up
// after a few tries in a row, so a broken setup isn't restarted forever; the setting stays
// on for the next launch.
void Controller::revive()
{
    if (!live_ || !enabled_ || device_.isEmpty() || backend_->running()) return;
    if (++tries_ > 5) {
        qCWarning(lcKoemori, "the effects keep stopping: giving up until they are turned on again");
        backend_->stop();
        enabled_ = false;
    } else {
        calm_.start();
        if (!startFx()) QTimer::singleShot(1000, this, &Controller::sourcesChanged);
    }
    emit stateChanged();
}

bool Controller::startFx()
{
    // We came up before the sound server did, and it turns out to be PipeWire.
    if (!backend_->running() && backend_->name() != "PipeWire" && Pulse::get().isPipeWire()) {
        backend_ = makeBackend();
        backend_->setExcluded(excludedApps());
    }
    const bool ok = backend_->start(dsp(), deviceSource());
    qCDebug(lcKoemori).noquote() << "effects" << (ok ? "running through" : "FAILED to start through") << backend_->name() << "from" << deviceSource();
    return ok;
}

void Controller::touched()
{
    if (!burst_.isActive()) { // first edit of a burst: what came before is the undo step
        undo_ << settled_;
        if (undo_.size() > 100) undo_.removeFirst();
        redo_.clear();
        emit historyChanged();
    }
    burst_.start();
    modified_ = true;
    changed();
}

// The sound is another one: keep it, show it, play it.
void Controller::changed()
{
    saveState();
    emit valuesChanged();
    emit stateChanged();
    if (live_) debounce_.start();
}

void Controller::setEnabled(bool on)
{
    if (on == enabled_) return;
    enabled_ = on;
    QSettings().setValue("enabled", on);
    if (live_) {
        tries_ = 0;
        if (on) revive(); // without an input: as soon as one appears
        else backend_->stop();
    }
    emit stateChanged();
}

void Controller::setMuted(bool on)
{
    if (on == muted_) return;
    muted_ = on;
    QSettings().setValue("muted", on);
    if (live_ && enabled_) backend_->update(dsp()); // at once
    emit valuesChanged();
    emit stateChanged();
}

Fx Controller::dsp() const
{
    Fx f = cur_;
    f.mute = muted_;
    return f;
}

int Controller::lowerInputVolume()
{
    for (const SourceInfo &s : Pulse::get().sources())
        if (s.name == deviceSource()) { // 12 dB down: the percent is a cubic scale
            const double percent = std::max(1.0, s.volume * std::pow(10, -12 / 60.0));
            volumeHold_.stop();
            Pulse::get().setSourceVolume(s.name, percent);
            return qRound(percent);
        }
    return 0;
}

QVariantMap Controller::fxMap() const
{
    QVariantMap m = fxToMap(cur_);
    m["mute"] = muted_;
    return m;
}

bool Controller::setFx(const QString &key, const QVariant &value)
{
    QVariantMap m = fxMap();
    if (!m.contains(key)) return false;
    bool number = false;
    value.toDouble(&number);
    const bool isBool = value.typeId() == QMetaType::Bool;
    if (m[key].typeId() == QMetaType::Bool ? !number : isBool || !number) return false; // toDouble() takes a bool too
    if (key == "mute") { setMuted(value.toBool()); return true; }
    m[key] = m[key].typeId() == QMetaType::Bool ? QVariant(value.toBool()) : value;
    const Fx next = fxFromMap(m);
    if (fxToMap(next) == fxToMap(cur_)) return true;
    cur_ = next;
    touched();
    return true;
}

void Controller::setSound(const Fx &f)
{
    checkpoint();
    cur_ = f;
    modified_ = true;
    settled_ = snapshot();
    changed();
}

void Controller::settle()
{
    if (burst_.isActive()) { burst_.stop(); settled_ = snapshot(); }
}

void Controller::checkpoint()
{
    settle();
    undo_ << snapshot();
    if (undo_.size() > 100) undo_.removeFirst();
    redo_.clear();
    emit historyChanged();
}

void Controller::restore(const Snapshot &s)
{
    cur_ = s.sound;
    preset_ = s.preset;
    modified_ = s.modified;
    settled_ = s;
    changed();
    emit historyChanged();
}

void Controller::resetHistory()
{
    burst_.stop();
    undo_.clear();
    redo_.clear();
    settled_ = snapshot();
    emit historyChanged();
}

bool Controller::undo()
{
    settle();
    if (undo_.isEmpty()) return false;
    redo_ << snapshot();
    restore(undo_.takeLast());
    return true;
}

bool Controller::redo()
{
    settle();
    if (redo_.isEmpty()) return false;
    undo_ << snapshot();
    restore(redo_.takeLast());
    return true;
}

bool Controller::neverUsed() const { return !QSettings().contains("enabled"); }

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

bool Controller::loadPreset(const QString &wanted)
{
    const QString name = currentName(wanted);
    if (!presets().contains(name)) return false;
    const Fx f = fxFromMap(presetFx(name));
    checkpoint();
    cur_ = f;
    preset_ = name;
    modified_ = false;
    settled_ = snapshot();
    changed();
    return true;
}

bool Controller::savePreset(const QString &raw)
{
    const QString name = raw.trimmed();
    if (!usableName(name) || builtin(name)) return false;
    QJsonObject o{{"name", name}, {"fx", QJsonObject::fromVariantMap(fxToMap(cur_))}};
    if (const QString note = presetHint(name); !note.isEmpty()) o["note"] = note; // saving over a preset keeps it
    if (!save(presetDir() + "/" + name + ".json", QJsonDocument(o).toJson())) return false;
    preset_ = name;
    modified_ = false;
    saveState();
    emit presetsChanged();
    emit stateChanged();
    return true;
}

bool Controller::deletePreset(const QString &name)
{
    if (builtin(name) || !usableName(name) || !QFile::remove(presetDir() + "/" + name + ".json")) return false;
    setPinned(name, false); // also emits presetsChanged
    if (preset_ == name) { // keep the sound, just detach it from the deleted preset
        modified_ = true;
        saveState();
        emit stateChanged();
    }
    return true;
}

// Pins, inputs and the undo history know presets by name: they follow the new one.
bool Controller::renamePreset(const QString &from, const QString &raw)
{
    const QString to = raw.trimmed();
    if (builtin(from) || !usableName(from) || builtin(to) || !usableName(to) || to.size() > 60) return false;
    if (!QFile::rename(presetDir() + "/" + from + ".json", presetDir() + "/" + to + ".json")) return false; // never overwrites
    QSettings s;
    QStringList pins = pinned();
    pins.replaceInStrings(QRegularExpression("^" + QRegularExpression::escape(from) + "$"), to);
    s.setValue("pinned", pins);
    s.beginGroup("sources");
    for (const QString &g : s.childGroups())
        if (s.value(g + "/preset").toString() == from) s.setValue(g + "/preset", to);
    s.endGroup();
    const auto follow = [&](QString &name) { if (name == from) name = to; };
    follow(preset_);
    follow(settled_.preset);
    for (Snapshot &x : undo_) follow(x.preset);
    for (Snapshot &x : redo_) follow(x.preset);
    emit presetsChanged();
    emit stateChanged();
    return true;
}

bool Controller::isBuiltin(const QString &name) const { return builtin(name) != nullptr; }

QString Controller::presetTitle(const QString &name) const
{
    const Builtin *b = builtin(name);
    return b ? tr(b->name) : name;
}

QString Controller::presetHint(const QString &name, bool translated) const
{
    if (const Builtin *b = builtin(name)) return translated ? tr(b->hint) : QString::fromUtf8(b->hint);
    bool ok = false;
    return readPreset(name, ok).value("note").toString();
}

bool Controller::setPresetNote(const QString &name, const QString &note)
{
    if (builtin(name) || !usableName(name)) return false;
    bool ok = false;
    QVariantMap m = readPreset(name, ok);
    if (!ok) return false;
    m["note"] = note.simplified().left(120);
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

QStringList Controller::pinned() const
{
    QStringList l = QSettings().value("pinned").toStringList();
    for (QString &n : l) n = currentName(n);
    const QStringList all = presets();
    l.removeIf([&](const QString &n) { return !all.contains(n); }); // deleted meanwhile
    return l;
}

bool Controller::importFile(const QUrl &url)
{
    QFile f(url.toLocalFile());
    if (!f.open(QIODevice::ReadOnly)) return false;
    const QJsonObject o = QJsonDocument::fromJson(f.read(1 << 20)).object();
    if (o["fx"].toObject().isEmpty()) return false;
    QString base = o["name"].toString().trimmed().left(50);
    if (!usableName(base)) base = QFileInfo(f).completeBaseName().left(50);
    if (!usableName(base)) return false;
    QString name = base;
    for (int i = 2; presets().contains(name); ++i) name = QString("%1 (%2)").arg(base).arg(i); // never over another one
    cur_ = fxFromMap(o["fx"].toObject().toVariantMap());
    touched();
    if (!savePreset(name)) return false;
    if (o.contains("note")) setPresetNote(name, o["note"].toString());
    return true;
}

bool Controller::exportFile(const QUrl &url) const
{
    QJsonObject o{{"name", preset_}, {"fx", QJsonObject::fromVariantMap(fxToMap(cur_))}};
    if (const QString note = presetHint(preset_, false); !builtin(preset_) && !note.isEmpty()) o["note"] = note;
    return save(url.toLocalFile(), QJsonDocument(o).toJson());
}

QString Controller::beforeRestore()
{
    return QStandardPaths::writableLocation(QStandardPaths::AppDataLocation) + "/before-restore.json";
}

bool Controller::backup(const QUrl &url) const // settings and every user preset, in one file
{
    const QSettings s;
    QJsonObject settings, own;
    for (const QString &k : s.allKeys())
        if (const auto v = QJsonValue::fromVariant(s.value(k)); !v.isNull()) settings[k] = v;
    for (const QString &name : presets()) {
        if (builtin(name)) continue;
        QFile f(presetDir() + "/" + name + ".json");
        if (!f.open(QIODevice::ReadOnly)) return false;
        own[name] = QJsonDocument::fromJson(f.readAll()).object();
    }
    const QJsonObject all{{"app", "koemori"}, {"version", 1}, {"autostart", Shell::autostartOn()}, {"settings", settings}, {"presets", own}};
    return save(url.toLocalFile(), QJsonDocument(all).toJson());
}

bool Controller::restoreBackup(const QUrl &url)
{
    QFile f(url.toLocalFile());
    if (!f.open(QIODevice::ReadOnly)) return false;
    const QJsonObject all = QJsonDocument::fromJson(f.read(32 << 20)).object();
    if (all["app"].toString() != "koemori" || !all["settings"].isObject() || !all["presets"].isObject()) return false;
    const QJsonObject settings = all["settings"].toObject(), own = all["presets"].toObject();
    for (auto it = own.begin(); it != own.end(); ++it) // names become file names
        if (!usableName(it.key()) || builtin(it.key()) || !it->toObject().contains("fx")) return false;

    if (!backup(QUrl::fromLocalFile(beforeRestore()))) return false;
    for (auto it = own.begin(); it != own.end(); ++it)
        if (!save(presetDir() + "/" + it.key() + ".json", QJsonDocument(it->toObject()).toJson())) return false;
    QSettings s;
    if (!settings.isEmpty()) s.clear(); // 0.1.0 wrote backups without the settings: keep ours then
    for (auto it = settings.begin(); it != settings.end(); ++it)
        s.setValue(it.key(), it->isArray() ? QVariant(it->toVariant().toStringList()) : it->toVariant());
    s.setValue("restored", true);
    s.sync();
    if (all["autostart"].isBool() && all["autostart"].toBool() != Shell::autostartOn()) Shell::writeAutostart(all["autostart"].toBool());
    return s.status() == QSettings::NoError;
}

bool Controller::takeRestored()
{
    QSettings s;
    const bool yes = s.value("restored").toBool();
    s.remove("restored");
    return yes;
}

void Controller::setExcluded(const QStringList &apps)
{
    QSettings().setValue("excluded", apps);
    backend_->setExcluded(apps);
}

QString Controller::status() const
{
    return QStringLiteral("%1\nSource: %2\nPreset: %3%4\nBackend: %5")
        .arg(enabled_ ? QStringLiteral("on") : QStringLiteral("off"), deviceLabel().isEmpty() ? "(none)" : deviceLabel(), preset_,
             modified_ ? " (modified)" : QString(), backend_->name() + (muted_ ? "\nMicrophone: muted" : ""));
}

QString Controller::config() const
{
    QStringList l;
    const QVariantMap m = fxMap();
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
        l << QStringLiteral("%1\t%2\t%3").arg(m["source"].toString(), m["kind"].toString(),
                                            m["key"] == device_.value("key") ? "*" : QString());
    }
    return l.join('\n');
}
