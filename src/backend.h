#pragma once
#include "micfx.h"
#include <QLoggingCategory>
#include <QStringList>
#include <functional>
#include <memory>

Q_DECLARE_LOGGING_CATEGORY(lcKoemori) // qCDebug(lcKoemori): shown with --verbose

inline constexpr const char *kFx = "koemori_mic";       // the virtual source apps record from
inline constexpr const char *kCapture = "koemori_capture"; // the filter-chain stream on the real mic

// Creates a virtual source "koemori_mic" fed by `source` (a real input device)
// and sends recorder apps through it. PipeWire first, PulseAudio fallback.
class Backend {
public:
    virtual ~Backend() = default;
    virtual bool start(const Fx &f, const QString &source) = 0; // source: real input's node/source name
    virtual void update(const Fx &f) = 0;
    virtual void stop() = 0;
    virtual bool running() = 0; // false after a sound server restart, until start()
    // Point the chain at another input while running; false = caller should restart.
    virtual bool retarget(const QString &source) { Q_UNUSED(source); return false; }
    virtual void setExcluded(const QStringList &) {} // apps that bypass the FX
    virtual void setOutputPeakCallback(std::function<void(double)>) {} // called with output peak (0..1)
    virtual QString name() const = 0;
};

std::unique_ptr<Backend> makeBackend(); // PipeWire if available, else PulseAudio
