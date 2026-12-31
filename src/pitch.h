#pragma once
#include <algorithm>
#include <array>
#include <cmath>

// Raises or lowers a voice, keeping its speed. Reads the last few ms faster or slower than
// they come in, and on running out jumps by the distance at which the wave looks the same
// (a whole number of its periods), fading from one place to the other. Adds 8 to 29 ms, and
// nothing at ratio 1.
// ponytail: moves the formants along (a chipmunk when far up) and doesn't filter what folds
// back above 24 kHz; a phase vocoder with formant correction if a natural voice is wanted.
class PitchShift {
public:
    explicit PitchShift(double rate = 48000)
        : fade_(int(rate * 0.008)), low_(fade_ + 4), minJump_(fade_), maxJump_(int(rate * 0.021)) {}

    void reset()
    {
        for (auto &r : ring_) r.fill(0);
        left_ = 0;
        now_ = old_ = 0;
    }

    void run(float &l, float &r, double ratio)
    {
        ring_[0][at_ & kMask] = l;
        ring_[1][at_ & kMask] = r;
        if (left_ == 0) {
            if ((ratio != 1) != (now_ > 0)) jump(ratio != 1 ? low_ : 0); // on, off
            else if (ratio > 1 && now_ < low_) jump(now_ + match(+1));
            else if (ratio < 1 && now_ > low_ + maxJump_) jump(now_ - match(-1));
        }
        if (now_ > 0 || left_ > 0) {
            const float old = 0.5f - 0.5f * float(std::cos(M_PI * left_ / fade_));
            float *out[] = {&l, &r};
            for (int c = 0; c < 2; ++c) *out[c] = left_ > 0 ? read(c, now_) * (1 - old) + read(c, old_) * old : read(c, now_);
            if (left_ > 0) --left_;
            if (now_ > 0) now_ += 1 - ratio;
            if (old_ > 0) old_ = std::max(2.0, old_ + 1 - ratio);
        }
        ++at_;
    }

private:
    static constexpr unsigned kSize = 8192, kMask = kSize - 1;

    void jump(double to) { old_ = now_; now_ = to; left_ = fade_; }

    float read(int c, double delay) const // 0 = the input itself
    {
        const auto &x = ring_[c];
        if (delay <= 0) return x[at_ & kMask];
        const unsigned whole = unsigned(std::ceil(delay));
        const float t = float(whole - delay);
        const unsigned i = at_ - whole;
        const float a = x[(i - 1) & kMask], b = x[i & kMask], d = x[(i + 1) & kMask], e = x[(i + 2) & kMask];
        return b + 0.5f * t * (d - a + t * (2 * a - 5 * b + 4 * d - e + t * (3 * (b - d) + e - a))); // Hermite
    }

    // How far back (+1) or ahead (-1) the wave looks most like here.
    int match(int way) const
    {
        const unsigned here = at_ - unsigned(now_);
        const auto mid = [this](unsigned i) { return ring_[0][i & kMask] + ring_[1][i & kMask]; };
        int best = maxJump_;
        float top = 0;
        const auto look = [&](int jump) {
            float xy = 0, yy = 1e-9f;
            for (int j = -fade_; j < fade_; j += 4) {
                const float y = mid(here + unsigned(j - way * jump));
                xy += mid(here + unsigned(j)) * y;
                yy += y * y;
            }
            if (const float s = xy / std::sqrt(yy); s > top) { top = s; best = jump; }
        };
        for (int j = minJump_; j <= maxJump_; j += 4) look(j);
        for (int j = std::max(minJump_, best - 3), end = std::min(maxJump_, best + 3); j <= end; ++j) look(j);
        return best;
    }

    std::array<float, kSize> ring_[2]{};
    unsigned at_ = 0;
    int fade_, low_, minJump_, maxJump_;
    int left_ = 0;             // of the fade from old_ to now_
    double now_ = 0, old_ = 0; // how long ago what is heard came in, in samples
};
