# Koemori Purevoice

<p align="center">
  <a href="https://github.com/Anifyuli/koemori/releases/download/v0.1.0/Koemori_Purevoice-0.1.0-x86_64.AppImage">
    <img src="https://raw.githubusercontent.com/Anifyuli/koemori/master/data/koemori.png" alt="Koemori Purevoice" width="128" height="128">
  </a>
</p>

<p align="center">
  <a href="https://github.com/Anifyuli/koemori/releases"><img alt="Release" src="https://img.shields.io/github/v/release/Anifyuli/koemori"></a>
  <a href="LICENSE"><img alt="License" src="https://img.shields.io/github/license/Anifyuli/koemori"></a>
  <a href="https://github.com/Anifyuli/koemori/actions/workflows/appimage.yml"><img alt="Build" src="https://img.shields.io/github/actions/workflow/status/Anifyuli/koemori/appimage.yml?branch=master"></a>
</p>

Voice effects for the microphone — noise reduction, noise gate, de-esser,
compressor, limiter, automatic gain control and gain. No equalizers; pure
voice cleanup for calls, streams and recordings.

Koemori creates a virtual microphone (`Koemori Purevoice`) that recording apps
use instead of the real input. It follows the default source automatically,
keeps a preset per source, and routes individual apps around the FX when needed.

![Koemori Voice page](https://raw.githubusercontent.com/Anifyuli/koemori/master/data/screenshots/voice.png)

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

## Install

Prebuilt packages are attached to each [release](https://github.com/Anifyuli/koemori/releases), and the package managers below update by themselves:

- **Fedora 43+** — Copr:

  ```sh
  sudo dnf copr enable anifyuliansyah/koemori
  sudo dnf install koemori
  ```

- **openSUSE Tumbleweed / Slowroll** — OBS (`home:shukaku`):

  ```sh
  sudo zypper addrepo https://download.opensuse.org/repositories/home:shukaku/openSUSE_Tumbleweed/home:shukaku.repo
  sudo zypper refresh
  sudo zypper install koemori
  ```

  On Slowroll, use `openSUSE_Slowroll` in place of `openSUSE_Tumbleweed`.

- **Debian 13+, Ubuntu 26.04+** — OBS (`home:shukaku`):

  ```sh
  REPO=Debian_13   # Debian_Testing, Debian_Unstable, xUbuntu_26.04, xUbuntu_26.10
  sudo mkdir -p /etc/apt/keyrings
  curl -fsSL "https://download.opensuse.org/repositories/home:/shukaku/$REPO/Release.key" | sudo gpg --dearmor -o /etc/apt/keyrings/home_shukaku.gpg
  echo "deb [signed-by=/etc/apt/keyrings/home_shukaku.gpg] https://download.opensuse.org/repositories/home:/shukaku/$REPO/ /" | sudo tee /etc/apt/sources.list.d/home_shukaku.list
  sudo apt update
  sudo apt install koemori
  ```

- **AppImage** — runs on Debian 12, Ubuntu 22.04 and newer:

  ```sh
  chmod +x Koemori_Purevoice-*-x86_64.AppImage
  ./Koemori_Purevoice-*-x86_64.AppImage
  ```

- **Flatpak** (experimental) — once the app is listed on [FlatPark](https://flatpark.org):

  ```sh
  flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
  flatpak remote-add --if-not-exists flatpark https://dl.flatpark.org/flatpark.flatpakrepo
  flatpak install flatpark io.github.anifyuli.koemori
  flatpak run io.github.anifyuli.koemori
  ```

  Until then, download the `.flatpak` bundle from Releases and run
  `flatpak install --user koemori.flatpak` (use the file's real name).

- **Arch** — `koemori-*.pkg.tar.zst` from Releases: `sudo pacman -U koemori-*.pkg.tar.zst`.

In the Flatpak, Koemori uses the PulseAudio engine over pipewire-pulse (same
effects, a little more latency); the PipeWire backend needs the other packages.

## Build

```sh
cmake -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build -j
./build/koemori
```

Requires Qt 6.5+, PipeWire or PulseAudio dev libraries, and a C++20 compiler.

## License

GPL-3.0-or-later. Icon and design assets: see the project page.
