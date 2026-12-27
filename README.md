# Koemori Purevoice

Voice effects for the microphone — noise reduction, noise gate, de-esser,
compressor, limiter, automatic gain control and gain. No equalizers; pure
voice cleanup for calls, streams and recordings.

Koemori creates a virtual microphone (`Koemori Purevoice`) that recording apps
use instead of the real input. It follows the default source automatically,
keeps a preset per source, and routes individual apps around the FX when needed.

## Effects

| Effect | What it does |
|---|---|
| Gain | Input level, −24…+24 dB |
| Auto Gain (AGC) | Holds the voice near a target level |
| Noise Reduction | Spectral subtraction with musical-noise smoothing |
| Noise Gate | Mutes the room when nobody talks |
| De-esser | Dynamic EQ that tames sibilance ("s", "sh") |
| Compressor | Even dynamics for broadcast voice |
| Limiter | Brick-wall ceiling so nothing clips |

Built-in presets: Natural, Clean Voice, Podcast, Gaming, Quiet Room,
Loud & Clear, Soft & Warm. Save your own per source.

## Usage

```sh
koemori                 # open the window (or the tray)
koemori status          # on/off, source, preset, backend
koemori on | off
koemori load Podcast
koemori set compDb -20
koemori config
koemori devices
koemori backup ~/koemori.json
koemori restore ~/koemori.json   # restarts Koemori
koemori quit
koemori --help
```

## How it works

- **PipeWire** (default): a separate `pipewire` client runs
  `libpipewire-module-filter-chain`. The chain captures the real source
  passively and exposes `Koemori Purevoice` as `Audio/Source`; a small
  `koemori-pipewire.so` module moves every `Stream/Input/Audio` from the real
  source onto the virtual one (except apps you bypass). Controls go through
  the `koemori_ladspa_control` metadata.
- **PulseAudio fallback** (and pipewire-pulse): `module-null-sink` +
  `module-remap-source` create the virtual source; a worker thread pipes the
  real source through the same DSP (`MicFx`) into the sink monitor.
- **DSP**: one LADSPA plugin (`koemori-fx.so`) implements the whole chain
  (gain → AGC → spectral NR → gate → de-esser → compressor → limiter), shared
  with the PulseAudio worker.

## Build

```sh
cmake -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build -j
./build/koemori
```

Requires Qt 6.5+, PipeWire or PulseAudio dev libraries, and a C++20 compiler.

## License

GPL-3.0-or-later. Icon and design assets: see the project page.
