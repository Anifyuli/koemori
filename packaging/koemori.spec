Name:           koemori
Version:        0.3.1
Release:        1%{?snap}%{?dist}
Summary:        Voice effects for the microphone
# Code GPL-3.0-or-later; bundled Material icons Apache-2.0, GitHub mark MIT;
# bundled Roboto font OFL-1.1; bundled RNNoise BSD-3-Clause
License:        GPL-3.0-or-later AND Apache-2.0 AND MIT AND OFL-1.1 AND BSD-3-Clause
URL:            https://github.com/Anifyuli/koemori
Source0:        %{url}/archive/v%{version}/%{name}-%{version}.tar.gz

BuildRequires:  cmake >= 3.21
BuildRequires:  gcc-c++
BuildRequires:  pkgconfig(libpulse-simple)
BuildRequires:  pkgconfig(libpipewire-0.3)
BuildRequires:  cmake(Qt6Quick) >= 6.6
BuildRequires:  cmake(Qt6QuickControls2)
BuildRequires:  cmake(Qt6Network)
BuildRequires:  cmake(Qt6Widgets)
BuildRequires:  cmake(Qt6DBus)
BuildRequires:  cmake(Qt6LinguistTools)
BuildRequires:  desktop-file-utils
BuildRequires:  hicolor-icon-theme

Recommends:     /usr/bin/pipewire
%if 0%{?suse_version}
Requires:       qt6-declarative-imports
Requires:       libQt6Svg6
%else
Requires:       qt6-qtdeclarative
Requires:       qt6-qtsvg
Requires:       hicolor-icon-theme
%endif

%description
Koemori Purevoice applies voice effects to your microphone: noise
reduction, noise gate, de-esser, compressor, limiter, automatic gain control
and gain — without equalizers. It creates a virtual microphone that recording
apps use, keeps a preset per source, and works on PipeWire or PulseAudio.

Run `koemori` to open the window, `koemori status` for the current state, or
`koemori --help` for the full command list.

%prep
%autosetup -n %{name}-%{version}

%build
%cmake -DCMAKE_BUILD_TYPE=Release -DCMAKE_SKIP_INSTALL_RPATH=ON
%cmake_build

%install
%cmake_install

%check
desktop-file-validate %{buildroot}%{_datadir}/applications/koemori.desktop
%ctest

%files
%license LICENSE data/fonts/OFL.txt data/icons/LICENSE.md src/rnnoise/COPYING
%doc README.md
%{_bindir}/koemori
%dir %{_libdir}/koemori
%{_libdir}/koemori/koemori-fx.so
%{_libdir}/koemori/koemori-pipewire.so
%{_datadir}/applications/koemori.desktop
%{_datadir}/metainfo/io.github.anifyuli.koemori.metainfo.xml
%{_datadir}/icons/hicolor/scalable/apps/koemori.svg
%{_datadir}/icons/hicolor/256x256/apps/koemori.png
%{_datadir}/icons/hicolor/symbolic/apps/koemori-symbolic.svg
%{_datadir}/bash-completion/completions/koemori
%dir %{_datadir}/zsh
%dir %{_datadir}/zsh/site-functions
%{_datadir}/zsh/site-functions/_koemori
%dir %{_datadir}/fish
%dir %{_datadir}/fish/vendor_completions.d
%{_datadir}/fish/vendor_completions.d/koemori.fish

%changelog
* Fri Jan 01 2027 Anifyuli - 0.3.1-1
- Settings and About: an icon in front of every section, to find it at a glance

* Thu Dec 31 2026 Anifyuli - 0.3.0-1
- Pitch: a voice changer in one knob, with two presets.

* Tue Dec 29 2026 Anifyuli - 0.2.5-1
- The headset jack and the built-in microphone keep their own volume.

* Tue Dec 29 2026 Anifyuli - 0.2.4-1
- "Lower mic volume" acts once per warning.

* Mon Dec 28 2026 Anifyuli - 0.2.3-1
- The names of the built-in presets are translated.

* Mon Dec 28 2026 Anifyuli - 0.2.2-1
- Calibration, meters and noise reduction ignore rumble under 80 Hz.

* Mon Dec 28 2026 Anifyuli - 0.2.1-1
- Level meters change colour with the level.
- A headset in the jack and the built-in microphone keep their own settings.

* Mon Dec 28 2026 Anifyuli - 0.2.0-1
- New Voice page with calibration and a warning when the microphone distorts;
  settings are kept, cleaner noise reduction, steadier routing.

* Mon Dec 28 2026 Anifyuli - 0.1.0-1
- First release: voice effects for the microphone — spectral noise reduction,
  noise gate, de-esser, compressor, limiter, AGC and gain; presets per source,
  recording-app routing, tray, CLI, i18n.
