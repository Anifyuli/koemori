#pragma once
#include <cmath>

// Takes out what lies under the voice: a laptop's own rumble can peak as high as speech
// and is hardly heard, but it fools everything that goes by level. 80 Hz, 24 dB/octave.
class LowCut {
public:
    explicit LowCut(double rate = 48000)
    {
        const double w0 = 2 * M_PI * 80 / rate, cw = std::cos(w0);
        const double q[2] = {0.5412, 1.3066}; // Butterworth, 4th order
        for (int i = 0; i < 2; ++i) {
            const double alpha = std::sin(w0) / (2 * q[i]), a0 = 1 + alpha;
            s_[i] = {(1 + cw) / 2 / a0, -2 * cw / a0, (1 - alpha) / a0};
        }
    }
    double run(double x)
    {
        for (Stage &s : s_) {
            const double y = s.b * (x - 2 * s.x1 + s.x2) - s.a1 * s.y1 - s.a2 * s.y2;
            s.x2 = s.x1; s.x1 = x; s.y2 = s.y1; s.y1 = y;
            x = y;
        }
        return x;
    }

private:
    struct Stage { double b, a1, a2, x1 = 0, x2 = 0, y1 = 0, y2 = 0; };
    Stage s_[2]{};
};
