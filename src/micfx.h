#pragma once
#include <cmath>
#include <deque>
#include <vector>

struct DenoiseState;

// One set of voice-effect settings. Plain numbers and bools so the same
// struct maps to QML properties, LADSPA control ports and the CLI.
struct Fx {
    double gainDb = 0;       // input trim, -24..+24 dB
    bool agc = false;        // automatic gain toward agcDb
    double agcDb = -20;      // AGC target level, dBFS
    bool noiseReduction = false;
    double nrAmount = 0.6;   // 0..1: how much of the estimated noise floor is removed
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
        return gainDb == 0 && !agc && !noiseReduction && !gate && !deesser && !compressor && !limiter && !mute;
    }
};

// Voice-effects chain for one stereo stream, interleaved float:
//   gain -> AGC -> spectral noise reduction -> gate -> de-esser -> compressor -> limiter
// The noise reducer works on ~43 ms frames (FFT overlap-add), so the whole
// chain has that much latency when it is on; everything else is sample-exact.
// One instance per stream; process() allocates nothing after setRate().
class MicFx {
public:
    explicit MicFx(double rate = 48000);
    ~MicFx();
    void setRate(double rate);
    void reset() { setRate(rate_); } // clear all filter state, keep settings
    void set(const Fx &f);
    const Fx &fx() const { return fx_; }
    // What the noise reducer adds when on, in samples (0 when off).
    double latencyFrames() const { return fx_.noiseReduction ? double(nrN_) : 0; }
    // n frames, interleaved L/R, processed in place.
    void process(float *data, long frames);
    // Peak of the last processed block (0..1, linear), for output metering.
    float outputPeak() const { return outputPeak_; }

private:
    struct Channel {
        std::deque<float> fifo;   // gained input waiting for spectral frames
        std::vector<float> ring;  // overlap-add accumulator, n_ slots
        std::vector<float> noise; // per-bin noise magnitude estimate
        std::vector<float> gain;  // per-bin smoothed gain
        long framesDone = 0;
        bool primed = false;
    };
    // De-esser high-pass state, per channel (RBJ biquad).
    struct Hp { double b0 = 1, b1 = 0, b2 = 0, a1 = 0, a2 = 0, x1 = 0, x2 = 0, y1 = 0, y2 = 0; };

    void specFrame(Channel &c, float *buf); // in place: windowed frame -> filtered frame
    void rnFrame(Channel &c, float *in, float *outBuf);
    double hpRun(Hp &h, double x) const;
    void setHpRate();
    void setupNr();
    void freeRn();

    Fx fx_;
    double rate_ = 48000;
    int n_ = 2048, hop_ = 512;   // spectral NR (fallback)
    int nrN_ = 480;               // active NR frame size (RNNoise=480, spectral=n_)
    std::vector<double> win_;    // periodic Hann, analysis and synthesis
    std::vector<double> tap_;    // overlap-add normalisation per hop phase
    Channel ch_[2];
    std::deque<float> out_[2];   // post-NR stream the dynamics stage reads
    std::vector<float> frameBuf_;// n_ scratch for specFrame
    std::vector<float> rnIn_;    // rnnoise frame scratch
    std::vector<float> rnOut_;   // rnnoise frame scratch
    std::vector<float> x1_;      // gained scratch, frames*2
    Hp hp_[2];
    bool hpRate_ = false;
    DenoiseState *rn_[2] = {nullptr, nullptr};
    bool useRnnoise_ = false;

    // Dynamics state (runs on the post-NR stream).
    double env_ = 0, envDb_ = -120;          // shared voice envelope
    double agcEnv_ = 0, agcGainDb_ = 0;
    double gateGainDb_ = 0, compGainDb_ = 0;
    double essEnv_ = 0, essGainDb_ = 0;
    double limEnv_ = 0, limGainDb_ = 0;
    double curGainDb_ = 0;                   // smoothed input trim
    float outputPeak_ = 0;                   // peak of the last processed block
};
