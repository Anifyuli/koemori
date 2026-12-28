cmake_minimum_required(VERSION 3.21)
project(koemori-purevoice VERSION 0.1.0 LANGUAGES CXX C)

set(CMAKE_CXX_STANDARD 20)
set(CMAKE_CXX_STANDARD_REQUIRED ON)

find_package(Qt6 6.5 REQUIRED COMPONENTS Quick QuickControls2 Network Widgets DBus LinguistTools Test)
find_package(PkgConfig REQUIRED)
pkg_check_modules(PULSE REQUIRED IMPORTED_TARGET libpulse libpulse-simple)
pkg_check_modules(PIPEWIRE REQUIRED IMPORTED_TARGET libpipewire-0.3)

qt_standard_project_setup(REQUIRES 6.5)

qt_add_executable(koemori
    src/main.cpp src/cli.cpp src/controller.cpp src/backend.cpp src/pulse.cpp
    src/micfx.cpp src/shell.cpp src/spectrum.cpp src/apps.cpp src/take.cpp)
file(GLOB ICONS RELATIVE ${CMAKE_CURRENT_SOURCE_DIR} data/icons/*.svg)
qt_add_qml_module(koemori URI Koemori QML_FILES Main.qml
    RESOURCES data/koemori.svg data/icons/koemori-symbolic-dark.svg data/icons/koemori-symbolic-light.svg data/fonts/Roboto.ttf data/fonts/OFL.txt
    CHANGELOG.md ${ICONS})
# UI translations, built into the binary (:/i18n/koemori_<lang>.qm). The CLI stays English.
qt_add_translations(koemori TS_FILES i18n/koemori_id.ts i18n/koemori_ja.ts
    i18n/koemori_zh_Hans.ts i18n/koemori_zh_Hant.ts i18n/koemori_zh_TW.ts
    LUPDATE_OPTIONS -locations none)
include(GNUInstallDirs)
# RNNoise (BSD) for noise suppression: prefer system lib, fallback to vendored self-contained copy.
pkg_check_modules(RNNOISE QUIET IMPORTED_TARGET rnnoise)
if(RNNOISE_FOUND)
    add_library(koemori-rnnoise INTERFACE)
    target_link_libraries(koemori-rnnoise INTERFACE PkgConfig::RNNOISE)
    message(STATUS "RNNoise: using system library (${RNNOISE_VERSION})")
else()
    add_library(koemori-rnnoise STATIC
        src/rnnoise/celt_lpc.c src/rnnoise/denoise.c src/rnnoise/kiss_fft.c
        src/rnnoise/pitch.c src/rnnoise/rnn.c src/rnnoise/rnn_data.c)
    target_include_directories(koemori-rnnoise PUBLIC ${CMAKE_CURRENT_SOURCE_DIR}/src/rnnoise)
    target_compile_definitions(koemori-rnnoise PRIVATE -DCOMPILE_OPUS)
    set_property(TARGET koemori-rnnoise PROPERTY POSITION_INDEPENDENT_CODE ON)
    if(NOT MSVC)
        target_compile_options(koemori-rnnoise PRIVATE -w)
    endif()
    message(STATUS "RNNoise: system library not found, using vendored self-contained copy")
endif()

# LADSPA plugin (the whole voice-FX chain), loaded by the PipeWire filter-chain. The app finds it next to
# itself (build dir) or at this path relative to its own (install, AppImage).
add_library(koemori-fx MODULE src/ladspa_koemori.cpp src/micfx.cpp)
target_link_libraries(koemori-fx PRIVATE koemori-rnnoise)
set_target_properties(koemori-fx PROPERTIES PREFIX "" CXX_VISIBILITY_PRESET hidden)
file(RELATIVE_PATH KOEMORI_PLUGIN_RELDIR "/${CMAKE_INSTALL_BINDIR}" "/${CMAKE_INSTALL_LIBDIR}/koemori")
# libpipewire lives in its own module, loaded on PipeWire only (see src/pwcontrol.h).
add_library(koemori-pipewire MODULE src/pwcontrol.cpp)
set_target_properties(koemori-pipewire PROPERTIES PREFIX "" CXX_VISIBILITY_PRESET hidden)
target_link_libraries(koemori-pipewire PRIVATE PkgConfig::PIPEWIRE PkgConfig::PULSE)
add_dependencies(koemori koemori-fx koemori-pipewire)
target_compile_definitions(koemori PRIVATE KOEMORI_VERSION="${PROJECT_VERSION}" KOEMORI_CMAKE_VERSION="${CMAKE_VERSION}"
    KOEMORI_PLUGIN_RELDIR="${KOEMORI_PLUGIN_RELDIR}")
target_link_libraries(koemori PRIVATE
    Qt6::Quick Qt6::QuickControls2 Qt6::Network Qt6::Widgets Qt6::DBus PkgConfig::PULSE koemori-rnnoise)

install(TARGETS koemori)
install(TARGETS koemori-fx koemori-pipewire LIBRARY DESTINATION ${CMAKE_INSTALL_LIBDIR}/koemori)
install(FILES data/koemori.desktop DESTINATION ${CMAKE_INSTALL_DATADIR}/applications)
install(FILES data/io.github.anifyuli.koemori.metainfo.xml DESTINATION ${CMAKE_INSTALL_DATADIR}/metainfo)
install(FILES data/koemori.svg DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/scalable/apps)
install(FILES data/koemori.png DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/256x256/apps)
install(FILES data/icons/koemori-symbolic-dark.svg DESTINATION ${CMAKE_INSTALL_DATADIR}/icons/hicolor/symbolic/apps RENAME koemori-symbolic.svg)
install(FILES completions/koemori.bash DESTINATION ${CMAKE_INSTALL_DATADIR}/bash-completion/completions RENAME koemori)
install(FILES completions/_koemori DESTINATION ${CMAKE_INSTALL_DATADIR}/zsh/site-functions)
install(FILES completions/koemori.fish DESTINATION ${CMAKE_INSTALL_DATADIR}/fish/vendor_completions.d)

enable_testing()
add_executable(dsp_test tests/dsp_tests.cpp src/micfx.cpp)
target_link_libraries(dsp_test PRIVATE koemori-rnnoise m)
target_compile_options(dsp_test PRIVATE -UNDEBUG) # the test is asserts: keep them in Release builds too
add_test(NAME dsp_test COMMAND dsp_test)
find_program(APPSTREAMCLI appstreamcli)
if(APPSTREAMCLI)
    add_test(NAME metainfo COMMAND ${APPSTREAMCLI} validate --no-net ${CMAKE_CURRENT_SOURCE_DIR}/data/io.github.anifyuli.koemori.metainfo.xml)
endif()
