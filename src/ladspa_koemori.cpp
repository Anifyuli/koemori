// LADSPA plugin "koemori_fx" for the PipeWire filter-chain: the MicFx voice
// chain as a stereo node. The LADSPA 1.1 ABI is declared here instead of
// needing the SDK header: it hasn't changed since 2002.
#include "micfx.h"
#include <algorithm>
#include <vector>

extern "C" {
typedef float LADSPA_Data;
typedef void *LADSPA_Handle;
typedef int LADSPA_Properties;
typedef int LADSPA_PortDescriptor;
typedef int LADSPA_PortRangeHintDescriptor;
struct LADSPA_PortRangeHint { LADSPA_PortRangeHintDescriptor HintDescriptor; LADSPA_Data LowerBound, UpperBound; };
struct LADSPA_Descriptor {
    unsigned long UniqueID;
    const char *Label;
    LADSPA_Properties Properties;
    const char *Name, *Maker, *Copyright;
    unsigned long PortCount;
    const LADSPA_PortDescriptor *PortDescriptors;
    const char *const *PortNames;
    const LADSPA_PortRangeHint *PortRangeHints;
    void *ImplementationData;
    LADSPA_Handle (*instantiate)(const LADSPA_Descriptor *, unsigned long rate);
    void (*connect_port)(LADSPA_Handle, unsigned long port, LADSPA_Data *data);
    void (*activate)(LADSPA_Handle);
    void (*run)(LADSPA_Handle, unsigned long samples);
    void (*run_adding)(LADSPA_Handle, unsigned long samples);
    void (*set_run_adding_gain)(LADSPA_Handle, LADSPA_Data gain);
    void (*deactivate)(LADSPA_Handle);
    void (*cleanup)(LADSPA_Handle);
};
}

namespace {
enum : int { PortInput = 1, PortOutput = 2, PortControl = 4, PortAudio = 8 };
enum : int { HintBelow = 1, HintAbove = 2, HintToggled = 4, HintDefault0 = 0x200 };
enum : int { HardRT = 4 };

enum : int {
    InL, InR, OutL, OutR,
    Gain, Agc, AgcTarget, Nr, NrAmount, Gate, GateThr, Deess, DeessThr,
    CompOn, CompThr, CompRatio, CompAtk, CompRel, Limiter, LimCeil, Mute, Pitch, Count
};

struct Node {
    LADSPA_Data *port[Count] = {};
    MicFx fx;
    std::vector<float> buf; // interleaved scratch
    explicit Node(double rate) : fx(rate) { buf.reserve(2 * 8192); } // PipeWire's largest block: no allocation in run()
};

const LADSPA_PortDescriptor kPorts[] = {
    PortInput | PortAudio, PortInput | PortAudio, PortOutput | PortAudio, PortOutput | PortAudio,
    PortInput | PortControl, PortInput | PortControl, PortInput | PortControl, PortInput | PortControl,
    PortInput | PortControl, PortInput | PortControl, PortInput | PortControl, PortInput | PortControl,
    PortInput | PortControl, PortInput | PortControl, PortInput | PortControl, PortInput | PortControl,
    PortInput | PortControl, PortInput | PortControl, PortInput | PortControl, PortInput | PortControl,
    PortInput | PortControl, PortInput | PortControl,
};
const char *const kNames[] = {
    "InL", "InR", "OutL", "OutR",
    "Gain", "AGC", "AGC Target", "Noise Reduction", "NR Amount", "Gate", "Gate Threshold",
    "De-esser", "De-ess Threshold", "Comp On", "Comp Threshold", "Comp Ratio", "Comp Attack",
    "Comp Release", "Limiter", "Limiter Ceiling", "Mute", "Pitch",
};
const LADSPA_PortRangeHint kHints[] = {
    {0, 0, 0}, {0, 0, 0}, {0, 0, 0}, {0, 0, 0},
    {HintBelow | HintAbove | HintDefault0, -24, 24},
    {HintToggled | HintBelow | HintAbove | HintDefault0, 0, 1},
    {HintBelow | HintAbove | HintDefault0, -50, -6},
    {HintToggled | HintBelow | HintAbove | HintDefault0, 0, 1},
    {HintBelow | HintAbove | HintDefault0, 0, 1},
    {HintToggled | HintBelow | HintAbove | HintDefault0, 0, 1},
    {HintBelow | HintAbove | HintDefault0, -90, -20},
    {HintToggled | HintBelow | HintAbove | HintDefault0, 0, 1},
    {HintBelow | HintAbove | HintDefault0, -60, -10},
    {HintToggled | HintBelow | HintAbove | HintDefault0, 0, 1},
    {HintBelow | HintAbove | HintDefault0, -60, 0},
    {HintBelow | HintAbove | HintDefault0, 1, 20},
    {HintBelow | HintAbove | HintDefault0, 1, 200},
    {HintBelow | HintAbove | HintDefault0, 10, 1000},
    {HintToggled | HintBelow | HintAbove | HintDefault0, 0, 1},
    {HintBelow | HintAbove | HintDefault0, -12, 0},
    {HintToggled | HintBelow | HintAbove | HintDefault0, 0, 1},
    {HintBelow | HintAbove | HintDefault0, -12, 12},
};

LADSPA_Handle instantiate(const LADSPA_Descriptor *, unsigned long rate) { return new Node(rate); }
void connect(LADSPA_Handle h, unsigned long port, LADSPA_Data *d)
{
    if (port < Count) static_cast<Node *>(h)->port[port] = d;
}
void activate(LADSPA_Handle h) { static_cast<Node *>(h)->fx.reset(); }
void run(LADSPA_Handle h, unsigned long n)
{
    Node *c = static_cast<Node *>(h);
    for (const LADSPA_Data *p : c->port)
        if (!p) return;
    Fx f;
    f.gainDb = *c->port[Gain];
    f.agc = *c->port[Agc] > 0.5f;
    f.agcDb = *c->port[AgcTarget];
    f.noiseReduction = *c->port[Nr] > 0.5f;
    f.nrAmount = *c->port[NrAmount];
    f.gate = *c->port[Gate] > 0.5f;
    f.gateDb = *c->port[GateThr];
    f.deesser = *c->port[Deess] > 0.5f;
    f.deessDb = *c->port[DeessThr];
    f.compressor = *c->port[CompOn] > 0.5f;
    f.compDb = *c->port[CompThr];
    f.compRatio = *c->port[CompRatio];
    f.compAttackMs = *c->port[CompAtk];
    f.compReleaseMs = *c->port[CompRel];
    f.limiter = *c->port[Limiter] > 0.5f;
    f.limiterDb = *c->port[LimCeil];
    f.mute = *c->port[Mute] > 0.5f;
    f.pitch = *c->port[Pitch];
    c->fx.set(f);
    if (c->buf.size() < n * 2) c->buf.resize(n * 2);
    for (unsigned long i = 0; i < n; ++i) {
        c->buf[2 * i] = c->port[InL][i];
        c->buf[2 * i + 1] = c->port[InR][i];
    }
    c->fx.process(c->buf.data(), long(n));
    for (unsigned long i = 0; i < n; ++i) {
        c->port[OutL][i] = c->buf[2 * i];
        c->port[OutR][i] = c->buf[2 * i + 1];
    }
}
void cleanup(LADSPA_Handle h) { delete static_cast<Node *>(h); }

const LADSPA_Descriptor kDescriptor = {
    0x4B4F454D, "koemori_fx", HardRT, "Koemori voice effects", "Koemori", "GPL-3.0-or-later",
    Count, kPorts, kNames, kHints, nullptr,
    instantiate, connect, activate, run, nullptr, nullptr, nullptr, cleanup,
};
} // namespace

extern "C" __attribute__((visibility("default"))) const LADSPA_Descriptor *ladspa_descriptor(unsigned long index)
{
    return index == 0 ? &kDescriptor : nullptr;
}
