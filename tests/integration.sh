#!/bin/bash
# The whole app against a private PipeWire: no sound card, and nothing of the user's
# session is touched. Usage: integration.sh <koemori binary> <jack.so>. Exits 77
# (skipped) without the programs it needs.
koemori=$(realpath "$1") jack=$(realpath "$2")
for p in pipewire wireplumber pipewire-pulse pactl parec python3; do command -v $p >/dev/null || { echo "skipped: no $p"; exit 77; }; done
t=$(mktemp -d) && mkdir -p "$t"/{run,cfg/wireplumber/wireplumber.conf.d} && chmod 700 "$t/run" || exit 1
export HOME=$t XDG_RUNTIME_DIR=$t/run XDG_CONFIG_HOME=$t/cfg XDG_DATA_HOME=$t/data XDG_STATE_HOME=$t/state XDG_CACHE_HOME=$t/cache
export DBUS_SESSION_BUS_ADDRESS=unix:path=$t/none DBUS_SYSTEM_BUS_ADDRESS=unix:path=$t/none QT_QPA_PLATFORM=offscreen
unset PULSE_SERVER PIPEWIRE_REMOTE PIPEWIRE_RUNTIME_DIR PULSE_RUNTIME_PATH FLATPAK_ID DISPLAY WAYLAND_DISPLAY
trap 'kill $(jobs -p) 2>/dev/null; wait 2>/dev/null; rm -rf "$t"' EXIT
cat > "$t/cfg/wireplumber/wireplumber.conf.d/test.conf" <<C
wireplumber.profiles = { main = { hardware.audio = disabled, hardware.bluetooth = disabled, hardware.video-capture = disabled,
                                  support.reserve-device = disabled, support.logind = disabled } }
C

fail() { echo "FAIL: $*"; "$koemori" status; pactl list short source-outputs; cat "$t/log"; exit 1; }
until_() { for _ in $(seq 60); do eval "$1" && return; sleep .1; done; fail "$1"; } # within 6 s
is() { [ "$2" = "$3" ] || fail "$1: \"$2\" instead of \"$3\""; }
get() { "$koemori" config "$1"; }
app=
start() { "$koemori" --headless >>"$t/log" 2>&1 & app=$!; until_ '"$koemori" status >/dev/null && [ -S "$t/run/koemori.sock" ]'; }
stop() { "$koemori" quit; wait $app; is "exit status" $? 0; }
source_of() { # which source the app with this name records from
    pactl -f json list source-outputs | python3 -I -c '
import json, subprocess, sys
names = dict(l.split("\t")[:2] for l in subprocess.check_output(["pactl", "list", "short", "sources"], text=True).splitlines())
print(*{names.get(str(o["source"])) for o in json.load(sys.stdin) if o["properties"].get("application.name") == sys.argv[1]})' "$1"
}
stays() { for _ in $(seq 8); do is "$1 stays" "$(source_of "$1")" "$2"; sleep .15; done; }

pipewire 2>/dev/null & sleep .3
wireplumber 2>/dev/null & pipewire-pulse 2>/dev/null &
until_ 'pactl info >/dev/null 2>&1'
for m in mic_a mic_b; do pactl load-module module-null-sink media.class=Audio/Source/Virtual sink_name=$m channel_map=stereo >/dev/null; done
until_ 'pactl set-default-source mic_a 2>/dev/null && [ "$(pactl get-default-source)" = mic_a ]'

echo "- settings survive a restart, per input, also when set with nothing running"
"$koemori" set compDb -33 || fail "offline set"
start
sleep 1; is "microphone left alone while hidden and off" "$(pactl list short source-outputs | wc -l)" 0
is "offline change" "$(get compDb)" "compDb = -33"
"$koemori" load Podcast && "$koemori" set compDb -30 && "$koemori" set mute on || fail "changes"
stop; start
is preset "$(get preset)" Podcast
is compDb "$(get compDb)" "compDb = -30"
"$koemori" set source mic_b; is "other input" "$(get preset)" Natural
"$koemori" set source auto; is "first input again" "$(get compDb)" "compDb = -30"

echo "- the jack and the built-in microphone keep their own sound"
stop; echo builtin >"$t/jack"
LD_PRELOAD=$jack JACK=$t/jack "$koemori" --headless >>"$t/log" 2>&1 & app=$!; until_ '[ -S "$t/run/koemori.sock" ] && "$koemori" status >/dev/null'
plug() { echo $1 >"$t/jack"; pactl set-source-volume mic_a $2; until_ "\"\$koemori\" status | grep -q '$1 — '"; }
is "settings from before ports" "$(get compDb)" "compDb = -30"
plug headset 90%; "$koemori" load Gaming
plug builtin 80%; is "built-in" "$(get compDb)" "compDb = -30"
plug headset 70%; is headset "$(get preset)" Gaming

echo "- and their own volume, which the sound server carries over"
# plug's volume is the one carried over; it has to differ, as only a change is reported here.
volume() { pactl get-source-volume mic_a | grep -o '[0-9]*%' | head -1; }
sleep 1.7; pactl set-source-volume mic_a 30%; sleep 1.3
plug builtin 31%; sleep 1.7; pactl set-source-volume mic_a 60%; sleep 1.3
plug headset 61%; until_ '[ "$(volume)" = 30% ]'
plug builtin 31%; until_ '[ "$(volume)" = 60% ]'
sleep 1.7; pactl set-source-volume mic_a 50%; sleep 1.3; is "the user's change" "$(volume)" 50%
plug headset 51%; until_ '[ "$(volume)" = 30% ]'
plug builtin 31%; until_ '[ "$(volume)" = 50% ]'
stop; start

echo "- no preset or undo opens a muted microphone"
"$koemori" load Gaming; is mute "$(get mute)" "mute = true"
"$koemori" set mute off

echo "- presets renamed after 0.2.2 are found by their old names"
"$koemori" load Meeting; "$koemori" pin Meeting; stop
sed -i 's/Meeting/Rapat/' "$(grep -rl --include=*.conf Meeting "$t/cfg")"; start
is "old name in the settings" "$(get preset)" Meeting
"$koemori" load Mengajar; is "old name on the command line" "$(get preset)" Teaching

echo "- undo, redo"
"$koemori" load Natural; "$koemori" set gainDb 5; "$koemori" undo; is undo "$(get gainDb)" "gainDb = 0"
"$koemori" redo; is redo "$(get gainDb)" "gainDb = 5"

echo "- bad values are refused or limited"
"$koemori" set compDb loud >/dev/null && fail "accepted a word"
"$koemori" set source nonsense >/dev/null && fail "accepted an unknown input"
"$koemori" set gainDb 900; is limit "$(get gainDb)" "gainDb = 24"

echo "- backup, restore"
"$koemori" load Podcast; "$koemori" set compDb -31; "$koemori" save Mine; "$koemori" pin Mine
"$koemori" backup "$t/b.json" || fail backup
"$koemori" load Natural; "$koemori" delete Mine
"$koemori" restore "$t/b.json" >/dev/null || fail restore
sleep 1; until_ '"$koemori" status >/dev/null && [ -S "$t/run/koemori.sock" ]' # it restarts by itself
is "restored preset" "$(get preset)" Mine
is "restored value" "$(get compDb)" "compDb = -31"
"$koemori" rename Mine Yours || fail rename; is renamed "$(get preset)" Yours
"$koemori" import "$t/data/Koemori/Purevoice/presets/Yours.json" || fail import
is "import keeps the original" "$(get preset)" "Mine"
stop

for backend in PipeWire PulseAudio; do
    echo "- $backend: routing"
    # A dead microphone left by a crash must not be in the way.
    pactl load-module module-null-sink sink_name=koemori_sink >/dev/null
    pactl load-module module-remap-source master=koemori_sink.monitor source_name=koemori_mic >/dev/null
    path=$PATH; [ $backend = PulseAudio ] && PATH=/nonexistent
    "$koemori" --headless >>"$t/log" 2>&1 & app=$!
    PATH=$path
    until_ '[ -S "$t/run/koemori.sock" ] && "$koemori" status | grep -q "Backend: $backend"'
    parec -d mic_a --client-name=Recorder >/dev/null 2>&1 & rec=$!
    until_ '[ "$(source_of Recorder)" = mic_a ]'
    "$koemori" on >/dev/null
    until_ '[ "$(source_of Recorder)" = koemori_mic ]'
    is "one virtual microphone" "$(pactl list short sources | grep -cw koemori_mic)" 1
    stays Recorder koemori_mic
    node=$(pactl list short sources | grep -w koemori_mic)
    "$koemori" set source mic_b; sleep .5
    is "same microphone after changing the input" "$(pactl list short sources | grep -w koemori_mic | cut -f1)" "$(cut -f1 <<<"$node")"
    stays Recorder koemori_mic
    "$koemori" set source auto; sleep .3
    "$koemori" off >/dev/null
    until_ '[ "$(source_of Recorder)" = mic_a ]'
    kill $rec
    stop
done
echo "all passed"
