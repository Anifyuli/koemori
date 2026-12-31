# Changelog

## 0.3.1 — 2027-01-01

- Settings and About: an icon in front of every section, to find it at a glance.

## 0.3.0 — 2026-12-31

- Pitch: a voice changer, up to an octave lower or higher, with two presets, Deep Voice and
  High Voice. Adds up to 29 ms while it is on, and nothing at 0.

## 0.2.5 — 2026-12-29

- The jack and the built-in microphone also keep their own volume. Where the sound card
  shows them as one input, plugging a headset in or out carried the volume over, so what
  suited one distorted on the other. Works while Koemori runs, also with the effects off.

## 0.2.4 — 2026-12-29

- "Lower mic volume" acts once per warning. The warning stayed for 8 seconds after a click,
  so it asked for more clicks, each 12 dB down, until the microphone was all but off. It now
  goes at once, comes back only if the microphone still distorts, and tells the new volume.

## 0.2.3 — 2026-12-28

- The built-in presets' names are translated. Mengajar, Rapat and Rekaman are now Teaching,
  Meeting and Recording in English and on the command line; the old names still work.

## 0.2.2 — 2026-12-28

- Calibration no longer fails with "Could not tell your voice from the room" when the
  microphone picks up rumble, as laptops' built-in ones do: it goes by what lies above
  80 Hz, and so do the level meters. The clip warning still looks at everything.
- Noise reduction also cuts that rumble, which auto gain and the gate took for a voice.

## 0.2.1 — 2026-12-28

- The level meters change colour with the level: amber when loud, red when about to clip.
  They replace the stripe in the microphone's meter.
- A headset in the jack and the built-in microphone each keep their own sound, also where
  the sound card shows them as one input. Both start from what that input had.

## 0.2.0 — 2026-12-28

- Settings are kept: every change is saved at once, for the input in use. Before, they
  were lost on quitting, and `koemori set` did nothing without a running instance.
- New Voice page: the microphone comes first, with its level before and after the
  effects, advice, mute and the voice test.
- Calibration on the Voice page: a few seconds of silence, a few of speech, and the
  effects fit your microphone, room and voice.
- Warns when the microphone itself is too loud and distorts, which no effect can repair,
  and turns it down with one click.
- Noise reduction no longer sounds hollow: the untouched and the cleaned voice were
  mixed 10 to 20 ms apart.
- The noise gate opens at once instead of swallowing the start of words, the limiter no
  longer ducks what the compressor already tamed, and auto gain holds still in pauses.
- PulseAudio engine (and Flatpak): recording apps no longer jump between the real and
  the virtual microphone, and there is less delay.
- Changing the input doesn't interrupt recording apps.
- A muted microphone stays muted when a preset is loaded or a change undone.
- Backups contain the settings, and restoring one no longer crashes.
- Undo covers the knobs too. The meters follow the input, and the output meter works.
- Follows the desktop's light or dark setting unless you choose a theme.
- New tray icon, drawn like Suzune's.
- The AppImage carries update information, for AppImageUpdate and similar tools.
- `--headless` really starts without a window, and the microphone is only listened to
  for the meters while the window is visible.

## 0.1.0 — 2026-12-28

- First release: voice effects for the microphone — gain, AGC, noise
  reduction, noise gate, de-esser, compressor and limiter (no EQ).
- Virtual source `Koemori Purevoice` on PipeWire (filter-chain + routing module)
  with a PulseAudio fallback.
- Presets per input source, recording-app list with per-app bypass, level meter,
  tray icon, autostart and CLI.
