// Preloaded by integration.sh: gives the test's mic_a two ports, like a laptop's built-in
// microphone and its headset jack. $JACK names the file that holds the active one.
#include <cstring>
#include <dlfcn.h>
#include <fstream>
#include <pulse/pulseaudio.h>

struct Call { pa_source_info_cb_t cb; void *data; };

extern "C" pa_operation *pa_context_get_source_info_list(pa_context *c, pa_source_info_cb_t cb, void *data)
{
    static const auto real = reinterpret_cast<decltype(&pa_context_get_source_info_list)>(dlsym(RTLD_NEXT, "pa_context_get_source_info_list"));
    return real(c, [](pa_context *c, const pa_source_info *i, int end, void *u) {
        auto *call = static_cast<Call *>(u);
        pa_source_port_info port{};
        pa_source_info with;
        std::string name;
        if (!end && !strcmp(i->name, "mic_a")) {
            std::getline(std::ifstream(getenv("JACK")), name);
            port.name = port.description = name.c_str();
            with = *i;
            with.n_ports = 2;
            with.active_port = &port;
            i = &with;
        }
        call->cb(c, i, end, call->data);
        if (end) delete call;
    }, new Call{cb, data});
}
