#include "backend.h"
#include "pulse.h"
#include "pwcontrol.h"
#include <QCoreApplication>
#include <QDir>
#include <QFile>
#include <QFileInfo>
#include <QLibrary>
#include <QProcess>
#include <QStandardPaths>
#include <pulse/error.h>
#include <pulse/simple.h>
#include <sys/prctl.h>
#include <atomic>
#include <cstdlib>
#include <cmath>
#include <map>
#include <mutex>
#include <set>
#include <thread>
#include <vector>

Q_LOGGING_CATEGORY(lcKoemori, "koemori", QtInfoMsg)

static QString num(double v) { return QString::number(v, 'f', 4); } // locale-independent

// Our own plugins: next to the binary in a build dir, else installed.
static QString pluginPath(const QString &file)
{
    const QString dir = QCoreApplication::applicationDirPath();
    for (const QString &p : {dir + "/" + file, dir + "/" KOEMORI_PLUGIN_RELDIR "/" + file})
        if (QFileInfo::exists(p)) return QFileInfo(p).canonicalFilePath();
    return {};
}

// Port name -> control value, shared by the graph config and live updates.
static std::map<std::string, float> controls(const Fx &f)
{
    return {
        {"fx:Gain", float(f.gainDb)},           {"fx:AGC", f.agc},
        {"fx:AGC Target", float(f.agcDb)},     {"fx:Noise Reduction", f.noiseReduction},
        {"fx:NR Amount", float(f.nrAmount)},   {"fx:Gate", f.gate},
        {"fx:Gate Threshold", float(f.gateDb)}, {"fx:De-esser", f.deesser},
        {"fx:De-ess Threshold", float(f.deessDb)}, {"fx:Comp On", f.compressor},
        {"fx:Comp Threshold", float(f.compDb)}, {"fx:Comp Ratio", float(f.compRatio)},
        {"fx:Comp Attack", float(f.compAttackMs)},         {"fx:Comp Release", float(f.compReleaseMs)}, {"fx:Limiter", f.limiter},             {"fx:Limiter Ceiling", float(f.limiterDb)},
        {"fx:Mute", f.mute},
    };
}

static QString controlInit(const Fx &f)
{
    QStringList parts;
    for (const auto &[k, v] : controls(f)) parts << QString("\"%1\" = %2").arg(QString::fromStdString(k), num(v));
    return parts.join(" ");
}

// ---------------------------------------------------------------- PipeWire
// Runs a separate `pipewire -c conf` client hosting libpipewire-module-filter-chain,
// and controls it over our own PipeWire connection.
class PipeWireBackend : public Backend {
    QProcess proc;
    QString target;   // real source node name the capture stream reads
    QStringList excluded;
    std::unique_ptr<PwControl> pw;
    std::map<std::string, float> sent;
    const QString fxPlugin = pluginPath("koemori-fx.so"); // empty: plugin missing, chain can't run

    QString conf(const Fx &f) const
    {
        const QString tgt = target.isEmpty() ? QString() : QString(" target.object = \"%1\"").arg(target);
        return QString(R"(
context.properties = { log.level = 0 }
context.spa-libs = {
    audio.convert.* = audioconvert/libspa-audioconvert
    support.*       = support/libspa-support
}
context.modules = [
    { name = libpipewire-module-rt args = { } flags = [ ifexists nofail ] }
    { name = libpipewire-module-protocol-native }
    { name = libpipewire-module-client-node }
    { name = libpipewire-module-adapter }
    { name = libpipewire-module-filter-chain
        args = {
            node.description = "Koemori Purevoice"
            media.name       = "Koemori Purevoice"
            audio.channels   = 2
            audio.position   = [ FL FR ]
            filter.graph = {
                nodes = [
                    { type = ladspa name = fx plugin = "%1" label = koemori_fx control = { %2 } }
                ]
                inputs  = [ "fx:InL" "fx:InR" ]
                outputs = [ "fx:OutL" "fx:OutR" ]
            }
            capture.props  = { node.name = "%3" node.passive = true node.dont-reconnect = true%4 }
            playback.props = { node.name = "%5" media.class = Audio/Source node.description = "Koemori Purevoice" media.name = "Koemori Purevoice" }
        }
    }
]
)").arg(fxPlugin, controlInit(f), kCapture, tgt, kFx);
    }

    void route()
    {
        std::set<std::string> x;
        for (const QString &app : excluded) x.insert(app.toStdString());
        pw->route(kFx, target.toStdString(), x, true);
    }

public:
    explicit PipeWireBackend(PwControl *control) : pw(control) {}
    ~PipeWireBackend() override { stop(); }
    QString name() const override { return "PipeWire"; }

    // Null without libpipewire or a `pipewire` program to run.
    static PwControl *connectPw()
    {
        if (QStandardPaths::findExecutable("pipewire").isEmpty()) return nullptr;
        static const auto make = reinterpret_cast<MakePwControl>(QLibrary::resolve(pluginPath("koemori-pipewire.so"), "makePwControl"));
        return make ? make() : nullptr;
    }

    bool start(const Fx &f, const QString &src) override
    {
        stop();
        if (fxPlugin.isEmpty()) { qCWarning(lcKoemori, "koemori-fx.so not found next to the app"); return false; }
        if (!pw || !pw->connected()) pw.reset(connectPw()); // the sound server restarted
        if (!pw) return false;
        target = src;

        const QString dir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
        QDir().mkpath(dir);
        const QString path = dir + "/filter-chain.conf";
        QFile file(path);
        if (!file.open(QIODevice::WriteOnly | QIODevice::Truncate)) return false;
        file.write(conf(f).toUtf8());
        file.close();
        sent = controls(f);

        // Child dies with us, so a crash never leaves a dangling source.
        proc.setChildProcessModifier([] { prctl(PR_SET_PDEATHSIG, SIGTERM); });
        if (lcKoemori().isDebugEnabled()) proc.setProcessChannelMode(QProcess::ForwardedErrorChannel);
        qCDebug(lcKoemori) << "starting: pipewire -c" << path;
        proc.start("pipewire", {"-c", path});
        if (!proc.waitForStarted()) { qCWarning(lcKoemori) << "could not start pipewire:" << proc.errorString(); return false; }
        if (!pw->waitForNode(kFx, 2000)) { qCWarning(lcKoemori, "the Koemori source did not appear"); stop(); return false; }
        route();
        return true;
    }

    void update(const Fx &f) override
    {
        if (proc.state() != QProcess::Running) return;
        std::vector<std::pair<std::string, float>> changed;
        for (const auto &[key, value] : controls(f))
            if (float &old = sent[key]; old != value) changed.emplace_back(key, old = value);
        pw->setParams(kFx, changed);
    }

    bool retarget(const QString &src) override
    {
        if (proc.state() != QProcess::Running || src == target || !pw->moveNode(kCapture, src.toStdString())) return false;
        target = src;
        route();
        return true;
    }

    // The filter process outlives a PipeWire restart, but its source doesn't.
    bool running() override
    {
        return proc.state() == QProcess::Running && pw && pw->connected() && pw->waitForNode(kFx, 0);
    }

    void setExcluded(const QStringList &apps) override
    {
        excluded = apps;
        if (proc.state() == QProcess::Running) route();
    }

    void stop() override
    {
        if (proc.state() == QProcess::Running && pw) pw->route({}, target.toStdString(), {}, false); // apps back on the real mic first
        if (proc.state() != QProcess::NotRunning) {
            proc.terminate();
            if (!proc.waitForFinished(1000)) proc.kill();
        }
        if (pw) pw->route({}, {}, {}, false);
    }
};

// -------------------------------------------------------------- PulseAudio
// module-null-sink + module-remap-source make "koemori_mic"; our thread moves the
// real source's audio through MicFx into the null sink's monitor.
class PulseBackend : public Backend {
    static constexpr const char *kSink = "koemori_sink";
    std::thread worker;
    std::atomic<bool> streaming{false};
    std::mutex m;
    Fx pending;
    bool dirty = false;
    QString source;   // real source name we record from
    QString wantSource;
    QStringList excluded;
    std::function<void(double)> onOutputPeak_;

    void applyRouting()
    {
        // Move recorder apps between the real source and koemori_mic as needed.
        const QString own = QString::number(QCoreApplication::applicationPid());
        QList<SourceInfo> srcs = Pulse::get().sources();
        QHash<int, QString> byIndex;
        for (const SourceInfo &s : srcs) byIndex[s.index] = s.name;
        const QString real = source.isEmpty() ? Pulse::get().defaultSource() : source;
        for (const SourceOutputInfo &o : Pulse::get().sourceOutputs()) {
            const QString app = o.props.value("application.name", o.props.value("node.name"));
            if (o.props["application.process.id"] == own) continue;
            const QString on = byIndex.value(int(o.source));
            const bool skip = excluded.contains(app);
            const QString want = (skip || on == kFx || on.isEmpty()) ? real : QString(kFx);
            if (!on.isEmpty() && on != want) Pulse::get().moveSourceOutput(o.index, want);
        }
    }

    void loop(std::string src)
    {
        const pa_sample_spec ss{PA_SAMPLE_FLOAT32LE, 48000, 2};
        constexpr uint32_t frames = 512, bytes = frames * 2 * sizeof(float);
        const pa_buffer_attr attr{uint32_t(-1), uint32_t(-1), uint32_t(-1), uint32_t(-1), bytes};
        MicFx fx(48000);
        float buf[frames * 2];
        while (streaming) {
            QString want;
            { std::lock_guard l(m); want = wantSource; }
            if (want != QString::fromStdString(src)) { // retarget: reconnect below
                src = want.toStdString();
                break;
            }
            int err = 0;
            pa_simple *in = pa_simple_new(nullptr, "Koemori Purevoice", PA_STREAM_RECORD, src.c_str(),
                                          "Koemori input", &ss, nullptr, &attr, &err);
            pa_simple *o = pa_simple_new(nullptr, "Koemori Purevoice", PA_STREAM_PLAYBACK, kSink,
                                         "Koemori output", &ss, nullptr, &attr, &err);
            if (!in || !o) { qWarning("Koemori stream failed: %s", pa_strerror(err)); std::this_thread::sleep_for(std::chrono::milliseconds(500)); continue; }
            while (streaming && pa_simple_read(in, buf, bytes, &err) >= 0) {
                { std::lock_guard l(m); if (dirty) { fx.set(pending); dirty = false; } }
                fx.process(buf, long(frames));
                if (onOutputPeak_) {
                    double pk = 0;
                    for (long i = 0; i < frames * 2; ++i) pk = std::max(pk, double(std::fabs(buf[i])));
                    onOutputPeak_(pk);
                }
                if (pa_simple_write(o, buf, bytes, &err) < 0) break;
            }
            if (in) pa_simple_free(in);
            if (o) pa_simple_free(o);
        }
        streaming = false;
    }

    static void unloadOurModules()
    {
        Pulse::get().unloadModules(QString("sink_name=") + kSink);
        Pulse::get().unloadModules(QString("source_name=") + kFx);
    }

public:
    ~PulseBackend() override { stop(); }
    QString name() const override { return "PulseAudio"; }

    bool start(const Fx &f, const QString &src) override
    {
        stop();
        unloadOurModules(); // leftovers from a crash
        source = wantSource = src;
        if (!Pulse::get().loadModule("module-null-sink", QString("sink_name=") + kSink
                                     + " sink_properties=device.description=\"Koemori\\ Purevoice\"")) return false;
        if (!Pulse::get().loadModule("module-remap-source", QString("master=") + kSink + ".monitor source_name=" + kFx
                                     + " source_properties=device.description=\"Koemori\\ Purevoice\"")) {
            unloadOurModules();
            return false;
        }
        {
            std::lock_guard l(m);
            pending = f;
            dirty = true;
        }
        streaming = true;
        worker = std::thread(&PulseBackend::loop, this, src.toStdString());
        applyRouting();
        return true;
    }

    void update(const Fx &f) override
    {
        std::lock_guard l(m);
        pending = f;
        dirty = true;
    }

    bool retarget(const QString &src) override
    {
        std::lock_guard l(m);
        wantSource = src;
        return true; // the worker notices and reconnects
    }

    bool running() override
    {
        if (streaming)
            for (const SourceInfo &s : Pulse::get().sources())
                if (s.name == kFx) return true;
        return false;
    }

    void setExcluded(const QStringList &apps) override
    {
        excluded = apps;
        if (streaming) applyRouting();
    }

    void setOutputPeakCallback(std::function<void(double)> cb) override { onOutputPeak_ = std::move(cb); }

    void stop() override
    {
        if (!worker.joinable()) { unloadOurModules(); return; }
        streaming = false;
        worker.join();
        applyRouting(); // nothing left to route to koemori_mic once it is gone; move all back
        unloadOurModules();
    }
};

std::unique_ptr<Backend> makeBackend()
{
    if (Pulse::get().isPipeWire())
        if (PwControl *pw = PipeWireBackend::connectPw()) return std::make_unique<PipeWireBackend>(pw);
    return std::make_unique<PulseBackend>(); // also works on PipeWire, through pipewire-pulse
}
