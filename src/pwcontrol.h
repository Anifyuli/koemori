#pragma once
#include <functional>
#include <set>
#include <string>
#include <utility>
#include <vector>

// Direct libpipewire connection, in its own module (koemori-pipewire.so) that is
// loaded on PipeWire only: the app itself starts on systems without libpipewire.
class PwControl {
public:
    virtual ~PwControl() = default;
    virtual bool connected() const = 0;
    virtual bool waitForNode(const std::string &name, int ms) = 0;
    virtual bool waitForGone(const std::string &name, int ms) = 0;
    // Filter controls ("fx:Gain") of the node, applied while it plays.
    virtual void setParams(const std::string &node, const std::vector<std::pair<std::string, float>> &params) = 0;
    // Points a stream node (our capture stream, or an app's recorder) at that source.
    virtual bool moveNode(const std::string &node, const std::string &source) = 0;
    // Keeps app capture streams going through `fx` (the virtual source) and
    // excluded apps on `device` (the real source), from the moment they link.
    // enabled=false: everything back on `device`. Empty fx: stop.
    virtual void route(const std::string &fx, const std::string &device,
                       const std::set<std::string> &excluded, bool enabled) = 0;
};

using MakePwControl = PwControl *(*)(); // "makePwControl"; null if it can't connect
