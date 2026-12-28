#pragma once
#include "micfx.h"
#include <QLoggingCategory>
#include <QStringList>
#include <memory>

Q_DECLARE_LOGGING_CATEGORY(lcKoemori) // qCDebug(lcKoemori): shown with --verbose

inline constexpr const char *kFx = "koemori_mic";       // the virtual source apps record from
inline constexpr const char *kCapture = "koemori_capture"; // the filter-chain stream on the real mic

// Creates a virtual source "koemori_mic" fed by `source` (a real input device)
// and sends recorder apps through it. PipeWire first, PulseAudio fallback.
class Backend {
public:
    virtual ~Backend() = default;
    // source: the real input's name. Also moves a running chain to another input.
    virtual bool start(const Fx &f, const QString &source) = 0;
    virtual void update(const Fx &f) = 0;
    virtual void stop() = 0;
    virtual bool running() = 0; // false after a sound server restart, until start()
    virtual void setExcluded(const QStringList &apps) = 0; // these bypass the FX; also re-checks every app
    virtual QString name() const = 0;
};

std::unique_ptr<Backend> makeBackend(); // PipeWire if available, else PulseAudio
