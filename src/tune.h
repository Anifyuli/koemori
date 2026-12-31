#pragma once
#include "micfx.h"
#include <algorithm>
#include <cmath>
#include <vector>

// Fits the effects to one microphone, room and voice, from the peak level of short blocks
// (dBFS, after LowCut) of silence and of speech.

// The level that `part` (0..1) of the blocks stay under.
inline double levelOf(std::vector<double> blocks, double part)
{
    if (blocks.empty()) return -100;
    const auto at = blocks.begin() + long(part * double(blocks.size() - 1));
    std::nth_element(blocks.begin(), at, blocks.end());
    return *at;
}

// Loud enough, and clear enough of the room, to tell the voice from the noise.
inline bool heardVoice(double room, double voice) { return voice > -55 && voice - room >= 12; }

// `f` keeps what this knows nothing about: the pitch, the de-esser and the limiter.
inline Fx tune(Fx f, double room, double voice)
{
    f.gainDb = std::clamp(std::round((-12 - voice) * 2) / 2, -24.0, 24.0); // loud words peak at -12 dBFS
    room += f.gainDb;
    voice += f.gainDb;
    f.noiseReduction = true;
    f.nrAmount = std::round(std::clamp(1 - (voice - room - 15) / 50, 0.2, 0.85) * 100) / 100;
    // Just above the room, but well under the voice's soft syllables.
    f.gate = true;
    f.gateDb = std::round(std::clamp(std::min(room + 6, voice - 20), -80.0, -30.0));
    // Auto gain holds still in pauses only while the room is under its -55 dB pause level:
    // in a louder one it would pull the noise up.
    f.agc = room < -58;
    f.agcDb = -20;
    f.compressor = true;
    f.compDb = -20;
    f.compRatio = 3;
    f.compAttackMs = 12;
    f.compReleaseMs = 180;
    return f;
}
