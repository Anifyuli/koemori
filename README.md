<div align="center">

<img src="https://raw.githubusercontent.com/Anifyuli/koemori/master/data/koemori.svg" alt="Koemori Purevoice logo" width="128">

# Koemori Purevoice

*Thy voice, most finely wrought*

Voice effects for your microphone on Linux: noise reduction, gate, de-esser,
compressor, limiter and auto gain, remembered per microphone. No equalizer; pure
voice cleanup for calls, streams and recordings.

[![License: GPL-3.0-or-later](https://img.shields.io/badge/license-GPL--3.0--or--later-blue)](LICENSE)
[![Release](https://img.shields.io/github/v/release/Anifyuli/koemori?include_prereleases)](https://github.com/Anifyuli/koemori/releases)
[![CI](https://github.com/Anifyuli/koemori/actions/workflows/ci.yml/badge.svg)](https://github.com/Anifyuli/koemori/actions/workflows/ci.yml)
[![AppImage](https://github.com/Anifyuli/koemori/actions/workflows/appimage.yml/badge.svg)](https://github.com/Anifyuli/koemori/actions/workflows/appimage.yml)
[![Copr](https://copr.fedorainfracloud.org/coprs/anifyuliansyah/koemori/package/koemori/status_image/last_build.png)](https://copr.fedorainfracloud.org/coprs/anifyuliansyah/koemori/)
[![OBS](https://build.opensuse.org/projects/home:shukaku/packages/koemori/badge.svg?type=default)](https://build.opensuse.org/package/show/home:shukaku/koemori)

<p><a href="https://flatpark.org/apps/io.github.anifyuli.koemori/"><img src="https://flatpark.org/badges/get-it-on-flatpark.svg" alt="Get it on FlatPark" height="48"></a></p>

**[Install](#-install)** · **[Set up your microphone](#-set-up-your-microphone)** · **[With Suzune](#-together-with-suzune)** · **[Command line](#-command-line)** · **[Build](#-build)**

<p><img src="https://raw.githubusercontent.com/Anifyuli/koemori/master/data/screenshots/voice.png" alt="The Voice page: microphone level, calibration, voice test and effects" width="720"></p>

| <img src="https://raw.githubusercontent.com/Anifyuli/koemori/master/data/screenshots/calibrate.png" alt="Calibration listening to the voice" width="270"><br>**Calibration** | <img src="https://raw.githubusercontent.com/Anifyuli/koemori/master/data/screenshots/clip.png" alt="Warning that the microphone is too loud" width="270"><br>**Warns when it distorts** | <img src="https://raw.githubusercontent.com/Anifyuli/koemori/master/data/screenshots/presets.png" alt="Presets" width="270"><br>**Presets** |
| :---: | :---: | :---: |

</div>

## ✨ Features

**Clean up the voice**

| Effect | What it does |
|---|---|
| Gain | Input level, −24…+24 dB |
| Auto Gain (AGC) | Holds the voice near a target level |
| Noise Reduction | RNNoise, a small neural network that keeps the voice, and a low cut for rumble under 80 Hz; adds 20 ms |
| Pitch | Voice changer: up to an octave lower or higher; adds up to 29 ms, and nothing at 0 |
| Noise Gate | Turns the room down when nobody talks |
| De-esser | Dynamic EQ that tames sibilance ("s", "sh") |
| Compressor | Even dynamics for broadcast voice |
| Limiter | Brick-wall ceiling so nothing clips |

**Get it right quickly**

- 🎯 **Calibration**: a few seconds of silence, a few of speech, and the effects fit your microphone, room and voice
- 🚨 **Clip warning**: tells you when the microphone itself distorts, and turns it down with one click
- 🎙️ **Voice test**: record a short take and hear what others hear
- ⚖️ **Original or with FX**: compare at any time (Ctrl+E)
- 🧭 **12 built-in presets**: Natural, Clean Voice, Teaching, Meeting, Recording, Podcast, Gaming, Quiet Room, Loud & Clear, Soft & Warm, Deep Voice, High Voice
- ↩️ **Undo and redo** for every change

**Fits your setup**

- 🔌 **Per-microphone settings**: each input keeps its own preset and changes; the headset jack and the built-in microphone also their own volume
- 📱 **Per-app control**: volume, mute and bypass for every recording app
- 🔇 **Mute** from the window, the tray or Ctrl+M
- 🔊 **PipeWire first**, with a PulseAudio fallback
- 🌏 **Speaks your language**: English, Indonesian, Japanese, Simplified and Traditional Chinese (incl. Taiwan)
- 💾 **Backup**: all settings and your presets in one file
- ⌨️ **Command line** with Bash, Zsh and Fish completion (`koemori help`)

## 📦 Install

| Your system | Get it from | Updates by itself |
| --- | --- | :---: |
| 🎩 [Fedora 43+](#fedora-43) | Copr | ✅ |
| 🦎 [openSUSE Tumbleweed, Slowroll](#opensuse-tumbleweed-and-slowroll) | OBS | ✅ |
| 🍥 [Debian 13+, Ubuntu 26.04+](#debian-13-and-ubuntu-2604) | OBS | ✅ |
| 🏔️ [Arch Linux](#arch-linux) | Package on Releases | ❌ |
| 📦 [Any other distro](#any-other-distro-appimage) | AppImage | ❌ |
| 🧩 [Flatpak](#flatpak) | FlatPark | ✅ |

### Fedora 43+

```sh
sudo dnf copr enable anifyuliansyah/koemori
sudo dnf install koemori
```

### openSUSE Tumbleweed and Slowroll

```sh
sudo zypper addrepo https://download.opensuse.org/repositories/home:shukaku/openSUSE_Tumbleweed/home:shukaku.repo
sudo zypper refresh
sudo zypper install koemori
```

On Slowroll, use `openSUSE_Slowroll` in place of `openSUSE_Tumbleweed`.

### Debian 13+ and Ubuntu 26.04+

```sh
REPO=Debian_13   # Debian_Testing, Debian_Unstable, xUbuntu_26.04, xUbuntu_26.10
sudo mkdir -p /etc/apt/keyrings
curl -fsSL "https://download.opensuse.org/repositories/home:/shukaku/$REPO/Release.key" | sudo gpg --dearmor -o /etc/apt/keyrings/home_shukaku.gpg
echo "deb [signed-by=/etc/apt/keyrings/home_shukaku.gpg] https://download.opensuse.org/repositories/home:/shukaku/$REPO/ /" | sudo tee /etc/apt/sources.list.d/home_shukaku.list
sudo apt update
sudo apt install koemori
```

### Arch Linux

Download `koemori-*.pkg.tar.zst` from [Releases](https://github.com/Anifyuli/koemori/releases/latest), then:

```sh
sudo pacman -U koemori-*.pkg.tar.zst
```

### Any other distro (AppImage)

Runs on Debian 12, Ubuntu 22.04 and newer. Download it from [Releases](https://github.com/Anifyuli/koemori/releases/latest), then:

```sh
chmod +x Koemori_Purevoice-*-x86_64.AppImage
./Koemori_Purevoice-*-x86_64.AppImage
```

To update, use a tool such as [AppImageUpdate](https://github.com/AppImageCommunity/AppImageUpdate): it downloads only what changed.

### Flatpak

From [FlatPark](https://flatpark.org/apps/io.github.anifyuli.koemori), a community Flatpak repository:

```sh
flatpak remote-add --if-not-exists flathub https://dl.flathub.org/repo/flathub.flatpakrepo
flatpak remote-add --if-not-exists flatpark https://dl.flatpark.org/flatpark.flatpakrepo
flatpak install flatpark io.github.anifyuli.koemori
flatpak run io.github.anifyuli.koemori
```

Without FlatPark, download the `.flatpak` bundle from [Releases](https://github.com/Anifyuli/koemori/releases/latest)
and run `flatpak install --user ./Koemori_Purevoice-*.flatpak`. It does not update by itself.

In the Flatpak, Koemori uses the PulseAudio engine over pipewire-pulse (same effects, a
little more latency); the PipeWire engine needs the other packages.

## 🎯 Set up your microphone

Do this first: a microphone that is too loud distorts in the sound card, before Koemori
or any other program gets to hear it, and nothing can repair that. On many laptops 100 %
is far too much, because it includes up to 60 dB of analog boost. Speak as loudly as you
ever will and watch the *Microphone* meter: the peaks should land between -24 and -6 dB,
before the bar turns amber. If it says *Clip*, use *Lower mic volume*.

Then press *Calibrate* on the Voice page: stay silent for three seconds, speak for five,
and gain, noise reduction, gate, auto gain and compressor are set for your voice and
room. Only levels are measured, nothing is recorded.

## 🎐 Together with Suzune

[Suzune Simpletune](https://github.com/Anifyuli/suzune) does the same for what you hear:
an equalizer for speakers and headphones. The two run side by side. Suzune only moves
apps that play, Koemori only apps that record, and either can be turned off or closed
without disturbing the other.

## 🐚 Command line

```sh
koemori                 # open the window (or the tray)
koemori status          # on/off, source, preset, backend
koemori on | off
koemori load Podcast
koemori set compDb -20
koemori config
koemori devices
koemori backup ~/koemori.json
koemori restore ~/koemori.json   # restarts a running Koemori
koemori quit
koemori --help
```

## 🔧 How it works

- **PipeWire** (default): a separate `pipewire` client runs
  `libpipewire-module-filter-chain`. The chain captures the real source
  passively and exposes `Koemori Purevoice` as `Audio/Source`; a small
  `koemori-pipewire.so` module moves every `Stream/Input/Audio` from the real
  source onto the virtual one (except apps you bypass), and changes the effect
  controls while they run.
- **PulseAudio fallback** (and pipewire-pulse): `module-null-sink` +
  `module-remap-source` create the virtual source; a worker thread pipes the
  real source through the same DSP (`MicFx`) into the sink monitor.
- **DSP**: one LADSPA plugin (`koemori-fx.so`) implements the whole chain
  (low cut → gain → AGC → RNNoise → gate → de-esser → compressor → limiter), shared
  with the PulseAudio worker.

## 🔨 Build

```sh
cmake -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build -j
./build/koemori
ctest --test-dir build --output-on-failure
```

Requires Qt 6.6+, the PipeWire and PulseAudio dev libraries, and a C++20 compiler. The
integration test runs the app against a private PipeWire; without WirePlumber and
`pactl` it is skipped.

## 📄 License

GPL-3.0-or-later. Icon and design assets: see the project page.
