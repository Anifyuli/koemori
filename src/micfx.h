#pragma once
#include "lowcut.h"
#include "pitch.h"
#include <array>

struct DenoiseState;

// One set of voice-effect settings. Plain numbers and bools so the same
// struct maps to QML properties, LADSPA control ports and the CLI.
struct Fx {
    double gainDb = 0;       // input trim, -24..+24 dB
    bool agc = false;        // automatic gain toward agcDb
    double agcDb = -20;      // AGC target level, dBFS
    bool noiseReduction = false;
    double nrAmount = 0.6;   // 0..1: how much of the estimated noise floor is removed
    double pitch = 0;        // semitones, -12..+12
    bool gate = false;       // downward expander
    double gateDb = -55;     // threshold, dBFS
    bool deesser = false;
    double deessDb = -30;    // sibilance threshold, dBFS
    bool compressor = false;
    double compDb = -24;     // threshold, dBFS
    double compRatio = 4;    // 1..20: 1 = no compression
    double compAttackMs = 15;
    double compReleaseMs = 180;
    bool limiter = true;     // safety ceiling
    double limiterDb = -1.0; // ceiling, dBFS
    bool mute = false;       // silence the output (bypasses the chain)

    bool isNeutral() const
    {
        return gainDb == 0 && !agc && !noiseReduction && pitch == 0 && !gate && !deesser && !compressor && !limiter && !mute;
    }
};

// Voice-effects chain for one stereo stream, interleaved float:
//   low cut (with noise reduction) -> gain -> AGC -> noise reduction (RNNoise) -> pitch -> gate -> de-esser -> compressor -> limiter
// The noise reducer works on 10 ms frames and adds 20 ms (latencyFrames()) when it is
// on, the pitch shifter up to 29 ms; everything else is sample-exact. Runs in the audio thread: only the constructor
// allocates.
class MicFx {
public:
    static constexpr int kFrame = 480; // RNNoise's frame: 10 ms at 48 kHz

    // RNNoise is trained at 48 kHz: both backends ask the sound server for that rate.
    explicit MicFx(double rate = 48000);
    ~MicFx();
    MicFx(const MicFx &) = delete;
    MicFx &operator=(const MicFx &) = delete;
    void reset(); // clear all filter state, keep settings
    void set(const Fx &f);
    const Fx &fx() const { return fx_; }
    // What the noise reducer adds when on, in samples (0 when off).
    int latencyFrames() const { return fx_.noiseReduction ? 2 * kFrame : 0; }
    // n frames, interleaved L/R, processed in place.
    void process(float *data, long frames);

private:
    struct Channel {
        DenoiseState *rn = nullptr;
        std::array<float, kFrame> in{};  // the frame being filled
        std::array<float, kFrame> dry{}; // the frame before it: RNNoise's output is one frame late
        std::array<float, kFrame> out{}; // the finished frame being played
    };
    // De-esser high-pass state, per channel (RBJ biquad).
    struct Hp { double b0 = 1, b1 = 0, b2 = 0, a1 = 0, a2 = 0, x1 = 0, x2 = 0, y1 = 0, y2 = 0; };

    void denoise(Channel &c);
    void clearNr();

    Fx fx_;
    double rate_;
    Channel ch_[2];
    int pos_ = 0; // in the noise reducer's frame, both channels
    Hp hp_[2];
    LowCut low_[2];
    PitchShift pitch_;

    // Dynamics state (runs on the post-NR stream).
    double env_ = 0;                         // shared voice envelope
    double inEnv_ = 0, agcEnv_ = 0, agcGainDb_ = 0;
    double gateGainDb_ = 0, compGainDb_ = 0;
    double essEnv_ = 0, essGainDb_ = 0;
    double limEnv_ = 0, limGainDb_ = 0;
    double curGainDb_ = 0;                   // smoothed input trim
};
