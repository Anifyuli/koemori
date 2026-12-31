import QtCore
import QtQuick
import QtQuick.Controls
import QtQuick.Controls.impl
import QtQuick.Controls.Material
import QtQuick.Dialogs
import QtQuick.Layouts

ApplicationWindow {
    id: win
    width: Math.min(sp(1080), Screen.desktopAvailableWidth || 1080)
    height: Math.min(sp(740), Screen.desktopAvailableHeight || 740)
    minimumWidth: Math.min(sp(980), Screen.desktopAvailableWidth || 980)
    minimumHeight: 580
    visible: false // main.cpp shows it, unless started with --headless
    title: "Koemori Purevoice"
    font.family: shell.systemFont ? shell.systemFontFamily : "Roboto"
    font.pixelSize: sp(14)
    // Text, icons and the boxes that hold them follow the desktop's font size, as far as
    // the screen has room for the whole layout.
    readonly property real textScale: Math.min(shell.fontScale, Math.max(1, (Screen.desktopAvailableWidth || 980) / 980))
    function sp(n) { return Math.round(n * textScale) }

    // ------------------------------------------------------------ appearance
    // Stored in the app's own QSettings file, group [appearance].
    Settings {
        id: look
        category: "appearance"
        property string theme: "system"         // dark | light | system | desktop (its whole colour scheme)
        property string accent: "#8BD8A8"       // a colour, or "system" for the desktop's accent
        property string visualizerStyle: "bars" // bars | peaks | mirror | dots | line | wave
    }
    // `koemori config theme light` and friends, on this running instance.
    Connections {
        target: shell
        function onAppearanceRequested(key, value) { look[key] = value }
    }
    Settings {
        id: hints
        category: "hints"
        property bool guideSeen: false
    }
    SystemPalette { id: sysPalette; colorGroup: SystemPalette.Active }
    readonly property bool desktopColors: look.theme === "desktop"
    readonly property bool dark: desktopColors ? luminance(sysPalette.window) < 0.18
                               : look.theme === "system" ? shell.desktopDark
                                                         : look.theme !== "light"
    readonly property color seed: look.accent === "system" ? sysPalette.highlight : look.accent
    readonly property real hue: Math.max(0, seed.hslHue) // grey seeds have hue -1

    // Material 3 style scheme from the seed's hue (tones approximated in HSL; the
    // default green reproduces Suzune's hand-picked dark palette).
    // "xInk" = M3 "on-x" (QML reserves on* names).
    function tone(s, l) { return Qt.hsla(win.hue, s, l, 1) }
    readonly property QtObject m3: desktopColors ? desktopScheme : accentScheme
    readonly property QtObject accentScheme: QtObject {
        readonly property color primary: win.dark ? win.tone(0.50, 0.70) : win.tone(1.0, 0.24)
        readonly property color primaryInk: win.dark ? win.tone(1.0, 0.11) : "#FFFFFF"
        readonly property color primaryContainer: win.dark ? win.tone(1.0, 0.16) : win.tone(0.75, 0.86)
        readonly property color primaryContainerInk: win.dark ? win.tone(0.75, 0.81) : win.tone(1.0, 0.10)
        readonly property color secondaryContainer: win.dark ? win.tone(0.15, 0.25) : win.tone(0.35, 0.86)
        readonly property color secondaryContainerInk: win.dark ? win.tone(0.30, 0.86) : win.tone(0.30, 0.12)
        readonly property color surface: win.dark ? win.tone(0.17, 0.07) : win.tone(0.30, 0.97)
        readonly property color surfaceContainerLow: win.dark ? win.tone(0.12, 0.10) : win.tone(0.25, 0.95)
        readonly property color surfaceContainer: win.dark ? win.tone(0.10, 0.12) : win.tone(0.20, 0.93)
        readonly property color surfaceContainerHigh: win.dark ? win.tone(0.07, 0.16) : win.tone(0.15, 0.91)
        readonly property color surfaceContainerHighest: win.dark ? win.tone(0.05, 0.20) : win.tone(0.12, 0.88)
        readonly property color surfaceInk: win.dark ? win.tone(0.10, 0.88) : win.tone(0.10, 0.10)
        readonly property color surfaceVariantInk: win.dark ? win.tone(0.08, 0.77) : win.tone(0.08, 0.28)
        readonly property color outline: win.dark ? win.tone(0.05, 0.56) : win.tone(0.05, 0.45)
        // M3 error roles (fixed red, not from the accent): destructive actions.
        readonly property color error: win.dark ? "#F2B8B5" : "#B3261E"
        readonly property color errorInk: win.dark ? "#601410" : "#FFFFFF"
        readonly property color outlineVariant: win.dark ? win.tone(0.07, 0.27) : win.tone(0.08, 0.78)
        readonly property color inverseSurface: win.dark ? win.tone(0.10, 0.88) : win.tone(0.07, 0.19)
        readonly property color inverseSurfaceInk: win.dark ? win.tone(0.07, 0.19) : win.tone(0.10, 0.93)
    }
    // The same roles from the desktop's own colours. Those come in any contrast, so
    // text hues are nudged until they reach 4.5:1 against what sits behind them.
    readonly property QtObject desktopScheme: QtObject {
        readonly property color ink: sysPalette.windowText
        readonly property color primary: win.legible(sysPalette.highlight, surfaceContainerHighest, ink)
        readonly property color primaryInk: win.contrast(primary, "#FFFFFF") >= win.contrast(primary, "#000000") ? "#FFFFFF" : "#000000"
        readonly property color primaryContainer: win.mix(surfaceContainerLow, sysPalette.highlight, 0.3)
        readonly property color primaryContainerInk: win.legible(ink, primaryContainer, primaryContainerEnd)
        readonly property color primaryContainerEnd: win.dark ? "#FFFFFF" : "#000000"
        readonly property color secondaryContainer: win.mix(sysPalette.window, sysPalette.highlight, 0.22)
        readonly property color secondaryContainerInk: win.legible(ink, secondaryContainer, primaryContainerEnd)
        readonly property color surface: sysPalette.window
        readonly property color surfaceContainerLow: win.contrast(sysPalette.base, sysPalette.window) > 1.04 ? sysPalette.base : win.mix(sysPalette.window, ink, 0.03)
        readonly property color surfaceContainer: win.mix(surfaceContainerLow, ink, 0.04)
        readonly property color surfaceContainerHigh: win.mix(surfaceContainerLow, ink, 0.07)
        readonly property color surfaceContainerHighest: win.mix(surfaceContainerLow, ink, 0.1)
        readonly property color surfaceInk: ink
        readonly property color surfaceVariantInk: win.legible(win.mix(ink, sysPalette.window, 0.3), surfaceContainerHighest, ink)
        readonly property color outline: win.mix(sysPalette.window, ink, 0.5)
        readonly property color outlineVariant: win.mix(sysPalette.window, ink, 0.2)
        readonly property color error: win.accentScheme.error
        readonly property color errorInk: win.accentScheme.errorInk
        readonly property color inverseSurface: ink
        readonly property color inverseSurfaceInk: sysPalette.window
    }

    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
    function mix(a, b, t) { return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1) }
    function luminance(c) { // WCAG
        const f = (v) => v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4)
        return 0.2126 * f(c.r) + 0.7152 * f(c.g) + 0.0722 * f(c.b)
    }
    function contrast(a, b) {
        const x = luminance(Qt.color(a)), y = luminance(Qt.color(b))
        return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05)
    }
    function legible(c, back, end) {
        for (let t = 0; t < 1; t += 0.1) if (contrast(mix(c, end, t), back) >= 4.5) return mix(c, end, t)
        return end
    }

    // The control a drag/wheel may change; others need a click first (so scrolling
    // the page or brushing past a knob never alters your voice by accident).
    property Item armed: null
    Shortcut { sequence: "Esc"; enabled: win.armed !== null; onActivated: win.armed = null }

    Material.theme: dark ? Material.Dark : Material.Light
    Material.background: m3.surface
    Material.primary: m3.primary
    Material.accent: m3.primary
    Material.foreground: m3.surfaceInk
    Material.containerStyle: Material.Outlined
    color: m3.surface

    readonly property int tipDelay: 1200 // ms of resting on a control before its tooltip shows

    function toast(msg) {
        snackLabel.text = msg
        snack.open()
        snackTimer.restart()
    }
    function kindName(k) { return k === "Input" ? qsTr("Input") : k } // the others are names
    // A dialog's standard button. Qt has no Indonesian of its own.
    function setTip(button, label, text) {
        button.text = label
        button.ToolTip.text = text
        button.ToolTip.delay = win.tipDelay
        button.ToolTip.visible = Qt.binding(() => button.hovered)
    }
    function db(v) { return (v > 0 ? "+" : "") + v.toFixed(1) }
    function toDbfs(linear) { return 20 * Math.log10(Math.max(linear, 1e-6)) }
    function num(t) { return parseFloat(String(t).replace(",", ".").replace(/[^0-9.\-]/g, "")) }
    function kindIcon(k) {
        return { Bluetooth: "bluetooth", Headphones: "headphones", Headset: "headphones", USB: "usb", HDMI: "tv", Laptop: "laptop" }[k] ?? "mic"
    }
    function fxBadges(m) {
        if (!m) return []
        const out = []
        if (m.nr) out.push(qsTr("NR"))
        if (m.pitch) out.push(qsTr("Pitch") + " " + db(m.pitch))
        if (m.gate) out.push(qsTr("Gate"))
        if (m.deess) out.push(qsTr("De-ess"))
        if (m.comp) out.push(qsTr("Comp"))
        if (m.limiter) out.push(qsTr("Limiter"))
        if (m.agc) out.push(qsTr("AGC"))
        if (m.gainDb && Math.abs(m.gainDb) >= 0.05) out.push(db(m.gainDb) + " dB")
        return out
    }

    property alias page: pages.currentIndex
    readonly property bool visualizing: shell.visualizer && pages.currentIndex !== 4 // not on About
    Binding {
        target: spectrum
        property: "active"
        value: (win.visualizing || pages.currentIndex === 0) && win.visible && win.visibility !== Window.Minimized
    }
    Binding { target: output; property: "active"; value: pages.currentIndex === 0 && spectrum.active }

    Shortcut { sequences: [StandardKey.Undo]; onActivated: fx.undo() }
    Shortcut { sequences: [StandardKey.Redo, "Ctrl+Shift+Z"]; onActivated: fx.redo() }
    Shortcut { sequence: "Ctrl+E"; onActivated: fx.enabled = !fx.enabled }
    Shortcut { sequence: "Ctrl+M"; onActivated: fx.muted = !fx.muted }

    // Closing the window keeps the FX running in the tray, like Suzune.
    onClosing: (close) => {
        if (shell.tray && shell.trayAvailable) { close.accepted = false; win.hide() }
        else Qt.quit()
    }

    Component.onCompleted: {
        if (fx.takeRestored()) toast(qsTr("Backup restored"))
        else if (fx.neverUsed() && !hints.guideSeen) guide.start()
    }

    // The tagline, penned letter by letter.
    QtObject {
        id: quill
        readonly property var lines: [
            // Victorian-flavoured, to the one who speaks (no full stops: taglines, not sentences)
            qsTr("Thy voice, most finely wrought"),
            qsTr("That every whispered word be plainly heard"),
            qsTr("To each listener, a most agreeable voice"),
            qsTr("Each syllable attended to with the utmost care"),
            qsTr("Hiss most subdued, diction most distinct, I daresay"),
            qsTr("Pray, speak freely, and be most clearly heard"),
            qsTr("A most harmonious contrivance, upon my word")
        ]
        property int index: 0
        readonly property string line: lines[index]
        readonly property int trail: 6
        readonly property int span: Math.max(...lines.map(l => l.length)) + trail
        property real pen: 0
        property bool leaving: false
        function ink(i) {
            const p = Math.max(0, Math.min(1, (pen - i) / trail)), e = p * p * (3 - 2 * p)
            return leaving ? 1 - e : e
        }
    }
    SequentialAnimation {
        running: win.visible
        loops: Animation.Infinite
        ScriptAction { script: { quill.pen = 0; quill.leaving = false } }
        NumberAnimation { target: quill; property: "pen"; from: 0; to: quill.span; duration: quill.span * 38 }
        PauseAnimation { duration: 6000 }
        ScriptAction { script: { quill.pen = 0; quill.leaving = true } }
        NumberAnimation { target: quill; property: "pen"; from: 0; to: quill.span; duration: quill.span * 16 }
        ScriptAction { script: { quill.pen = 0; quill.index = (quill.index + 1) % quill.lines.length; quill.leaving = false } }
    }

    // ------------------------------------------------------- top app bar
    header: ToolBar {
        Material.background: win.m3.surface
        Material.elevation: 0
        height: win.sp(64)
        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 24
            anchors.rightMargin: 16
            spacing: 12
            ColumnLayout {
                Layout.alignment: Qt.AlignVCenter
                spacing: 0
                Label { text: "Koemori Purevoice"; font.pixelSize: win.sp(22); font.weight: Font.DemiBold }
                Tagline { font.pixelSize: win.sp(13) }
            }
            Item { Layout.fillWidth: true }
            // Current preset: plain text, not a button.
            RowLayout {
                spacing: 6
                Layout.rightMargin: 12 // line up with the content cards' right edge
                Layout.alignment: Qt.AlignVCenter
                IconImage {
                    source: "data/icons/star_fill.svg"
                    sourceSize: Qt.size(win.sp(16), win.sp(16))
                    color: win.m3.primary
                    Layout.alignment: Qt.AlignVCenter
                }
                Label {
                    text: qsTr("Preset")
                    font.pixelSize: win.sp(14)
                    color: win.m3.surfaceVariantInk
                    Layout.alignment: Qt.AlignVCenter
                }
                Label {
                    text: fx.presetTitle(fx.preset) + (fx.modified ? qsTr(" (modified)") : "")
                    font.pixelSize: win.sp(14)
                    font.weight: Font.Medium
                    color: win.m3.surfaceInk
                    elide: Text.ElideRight
                    Layout.maximumWidth: win.sp(240)
                    Layout.alignment: Qt.AlignVCenter
                }
            }
        }
    }

    // Every "ToolTip.text" shares one tooltip: dress it in the accent colour.
    Item {
        id: tipStyle
        readonly property ToolTip shared: ToolTip.toolTip
        Component.onCompleted: {
            const popup = shared.background.parent
            shared.background = tipBack.createObject(popup)
            shared.contentItem = tipText.createObject(popup)
        }
        Component { id: tipBack; Rectangle { implicitHeight: 32; radius: 8; color: win.m3.primary } }
        Component {
            id: tipText
            Text {
                text: tipStyle.shared.text
                font.family: win.font.family
                font.pixelSize: win.sp(12)
                font.weight: Font.Medium
                color: win.m3.primaryInk
                wrapMode: Text.WordWrap
                verticalAlignment: Text.AlignVCenter
            }
        }
    }

    // A click on empty space lets go of the selected slider or knob (as Esc does).
    TapHandler { onTapped: win.armed = null }

    RowLayout {
        anchors.fill: parent
        spacing: 0

        // ------------------------------------------------ navigation drawer
        ColumnLayout {
            Layout.fillHeight: true
            Layout.preferredWidth: win.sp(256)
            Layout.maximumWidth: win.sp(256)
            Layout.minimumWidth: win.sp(256)
            Layout.margins: 12
            spacing: 6

            // Material Symbols: outlined at rest, filled when active (M3 navigation).
            NavItem { text: qsTr("Voice"); tip: qsTr("Levels, voice test and microphone effects"); index: 0; iconName: "mic"; iconActive: "mic" }
            NavItem { text: qsTr("Presets"); tip: qsTr("Pick, save, import and export presets"); index: 1; iconName: "star"; iconActive: "star_fill" }
            NavItem { text: qsTr("Apps"); tip: qsTr("Volume, mute and bypass for each recording app"); index: 2; iconName: "speaker"; iconActive: "speaker_fill" }
            NavItem { text: qsTr("Settings"); tip: qsTr("Microphone, startup and appearance"); index: 3; iconName: "settings"; iconActive: "settings_fill" }
            NavItem { text: qsTr("About"); tip: qsTr("Version, credits and technical details"); index: 4; iconName: "info"; iconActive: "info_fill" }
            Item { Layout.fillHeight: true }

            Compare { Layout.fillWidth: true; Layout.bottomMargin: 6 }

            // Current input (detected or pinned).
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: inCol.implicitHeight + 32
                radius: 12
                color: win.m3.surfaceContainer
                RowLayout {
                    id: inCol
                    anchors.fill: parent
                    anchors.margins: 16
                    spacing: 12
                    Rectangle {
                        Layout.alignment: Qt.AlignTop
                        width: win.sp(40); height: width; radius: width / 2
                        color: win.m3.secondaryContainer
                        IconImage {
                            anchors.centerIn: parent
                            source: "data/icons/" + win.kindIcon(fx.deviceKind) + ".svg"
                            sourceSize: Qt.size(win.sp(22), win.sp(22))
                            color: win.m3.secondaryContainerInk
                        }
                    }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 2
                        Label { text: qsTr("Input"); color: win.m3.primary; font.pixelSize: win.sp(12); font.weight: Font.Medium }
                        Label {
                            text: fx.deviceLabel || qsTr("No input found")
                            font.pixelSize: win.sp(14)
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                            maximumLineCount: 3
                        }
                        Label {
                            text: win.kindName(fx.deviceKind) + (fx.source ? qsTr(" · pinned") : qsTr(" · automatic"))
                            color: win.m3.surfaceVariantInk
                            font.pixelSize: win.sp(12)
                        }
                    }
                }
            }
        }

        // ---------------------------------------------------------- content
        ColumnLayout {
            id: contentCol
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: 12
            Layout.bottomMargin: 12 // same as the sidebar, so both bottoms line up
            Layout.rightMargin: 16
            spacing: 12

            Rectangle {
                Layout.fillWidth: true
                visible: win.visualizing
                implicitHeight: 128
                radius: 12
                color: win.m3.surfaceContainerLow
                SpectrumView { anchors.fill: parent; anchors.margins: 12 }
            }

            Rectangle {
                visible: shell.updated
                Layout.fillWidth: true
                implicitHeight: updateRow.implicitHeight + 16
                radius: 12
                color: win.m3.secondaryContainer
                RowLayout {
                    id: updateRow
                    anchors.fill: parent
                    anchors.margins: 8
                    anchors.leftMargin: 16
                    spacing: 12
                    Label {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        color: win.m3.secondaryContainerInk
                        font.pixelSize: win.sp(13)
                        text: qsTr("Koemori was updated. Restart it to use the new version; microphone audio pauses for a moment.")
                    }
                    TextButton {
                        text: qsTr("Restart")
                        tip: qsTr("Close Koemori and open the new version")
                        Material.foreground: win.m3.secondaryContainerInk
                        onClicked: shell.restartRequested()
                    }
                }
            }

            // Main pane: pages scroll inside it.
            Rectangle {
                id: pane
                Layout.fillWidth: true
                Layout.fillHeight: true
                radius: 12
                color: win.m3.surfaceContainerLow
                clip: true
                StackLayout {
                    id: pages
                    anchors.fill: parent
                    anchors.margins: 12
                    currentIndex: 0
                    onCurrentIndexChanged: win.armed = null
                    LazyPage { sourceComponent: Component { VoicePage {} } }
                    LazyPage { sourceComponent: Component { PresetsPage {} } }
                    LazyPage { sourceComponent: Component { AppsPage {} } }
                    LazyPage { sourceComponent: Component { SettingsPage {} } }
                    LazyPage { sourceComponent: Component { AboutPage {} } }
                }
            }
        }
    }

    // ---------------------------------------------------------- components

    // Built on the first visit, then kept: pages nobody opens cost no memory.
    component LazyPage: Loader {
        readonly property bool current: StackLayout.isCurrentItem
        active: false
        onCurrentChanged: if (current) active = true
        Component.onCompleted: if (current) active = true
    }

    component Tagline: Item {
        id: tag
        property font font
        font.family: "serif" // book lettering, whatever the interface font is
        font.italic: true
        Accessible.role: Accessible.StaticText
        Accessible.name: quill.line
        implicitWidth: metrics.advanceWidth(quill.line)
        implicitHeight: metrics.height
        FontMetrics { id: metrics; font: tag.font }
        Repeater {
            model: Array.from(quill.line)
            delegate: Label {
                required property string modelData
                required property int index
                readonly property real ink: quill.ink(index)
                text: modelData
                x: metrics.advanceWidth(quill.line.slice(0, index))
                font: tag.font
                color: win.m3.primary
                opacity: ink
                transform: Translate { y: (quill.leaving ? -7 : 7) * (1 - ink) }
                Accessible.ignored: true
            }
        }
    }

    component NavItem: ItemDelegate {
        id: nav
        required property int index
        property string iconName
        property string iconActive: iconName
        property string tip
        ToolTip.visible: hovered && tip !== ""
        ToolTip.delay: win.tipDelay
        ToolTip.text: tip
        Accessible.description: tip
        readonly property bool current: pages.currentIndex === index
        Layout.fillWidth: true
        implicitHeight: win.sp(56)
        leftPadding: 16
        focusPolicy: Qt.StrongFocus
        onClicked: pages.currentIndex = index
        Accessible.role: Accessible.PageTab
        Accessible.selectable: true
        Accessible.selected: current
        background: Rectangle {
            radius: height / 2
            color: nav.current ? win.m3.secondaryContainer
                               : nav.hovered ? win.alpha(win.m3.surfaceInk, 0.08) : "transparent"
            FocusRing { control: nav }
        }
        contentItem: RowLayout {
            spacing: 12
            IconImage {
                source: "data/icons/" + (nav.current ? nav.iconActive : nav.iconName) + ".svg"
                sourceSize: Qt.size(win.sp(24), win.sp(24))
                color: nav.current ? win.m3.secondaryContainerInk : win.m3.surfaceVariantInk
            }
            Label {
                text: nav.text
                Layout.fillWidth: true
                font.pixelSize: win.sp(14)
                font.weight: Font.Medium
                color: nav.current ? win.m3.secondaryContainerInk : win.m3.surfaceVariantInk
            }
        }
    }

    // M3 filled card.
    component Card: Pane {
        Layout.fillWidth: true
        padding: 16
        Material.background: win.m3.surfaceContainer
        Material.elevation: 0
        Material.roundedScale: Material.MediumScale
    }

    // Qt's Material style dims with white in a dark theme, which washes the window out.
    component ModalDialog: Dialog {
        modal: true
        Material.background: win.m3.surfaceContainerHigh
        Overlay.modal: Rectangle {
            color: Qt.rgba(0, 0, 0, win.dark ? 0.6 : 0.4)
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }
    }

    // A slim pill with no track: the style's own bar is 15 px of grey.
    component ThinBar: ScrollBar {
        id: bar
        padding: 2
        minimumSize: 0.08
        background: Item {}
        contentItem: Rectangle {
            implicitWidth: 4; implicitHeight: 4
            radius: 2
            visible: bar.size < 1
            color: win.alpha(win.m3.surfaceInk, bar.pressed ? 0.6 : bar.hovered ? 0.45 : 0.25)
        }
    }

    component Page: Flickable {
        id: page
        default property alias content: col.data
        contentHeight: col.implicitHeight + 8
        boundsBehavior: Flickable.StopAtBounds
        clip: true
        // In the empty margin between the pane and the window's edge, clear of the content.
        ScrollBar.vertical: ThinBar {
            parent: win.contentItem
            visible: page.visible
            x: contentCol.x + contentCol.width + (16 - width) / 2
            y: contentCol.y + pane.y
            height: pane.height
        }
        TapHandler { onTapped: win.armed = null }
        // Tab brings the control it lands on into view.
        Connections {
            target: win
            function onActiveFocusItemChanged() { Qt.callLater(page.reveal) }
        }
        function reveal() {
            const it = win.activeFocusItem
            if (!it || ![Qt.TabFocusReason, Qt.BacktabFocusReason].includes(it.focusReason)) return
            let p = it
            while (p && p !== col) p = p.parent
            if (!p) return
            const top = it.mapToItem(col, 0, 0).y - 24, bottom = top + it.height + 48
            if (top < contentY) contentY = Math.max(0, top)
            else if (bottom > contentY + height) contentY = Math.max(0, Math.min(contentHeight, bottom) - height)
        }
        ColumnLayout {
            id: col
            width: parent.width
            spacing: 12
        }
    }

    // M3 tonal / outline / danger pill button.
    component ActionButton: Button {
        id: action
        property string tip
        ToolTip.visible: hovered && tip !== ""
        ToolTip.delay: win.tipDelay
        ToolTip.text: tip
        Accessible.description: tip
        property string kind: "tonal" // tonal | outline | danger
        readonly property color ink: kind === "tonal" ? win.m3.primaryContainerInk
                                   : kind === "danger" ? win.m3.errorInk : win.m3.primary
        icon.width: win.sp(18); icon.height: win.sp(18)
        icon.color: enabled ? ink : Material.hintTextColor
        leftPadding: icon.source.toString() ? 16 : 24
        rightPadding: 24
        contentItem: IconLabel {
            spacing: action.spacing
            mirrored: action.mirrored
            display: action.display
            icon: action.icon
            text: action.text
            font: action.font
            color: action.icon.color
        }
        background: Rectangle {
            implicitWidth: 64
            implicitHeight: win.sp(action.Material.buttonHeight)
            radius: height / 2
            color: action.kind === "outline" ? "transparent"
                 : !action.enabled ? win.alpha(win.m3.surfaceInk, 0.12)
                 : action.kind === "danger" ? win.m3.error : win.m3.primaryContainer
            border.width: action.kind === "outline" ? 1 : 0
            border.color: action.enabled ? win.m3.outline : win.alpha(win.m3.surfaceInk, 0.12)
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: action.ink
                opacity: action.down ? 0.16 : action.visualFocus ? 0.12 : action.hovered ? 0.08 : 0
                Behavior on opacity { NumberAnimation { duration: 100 } }
            }
            FocusRing { control: action }
        }
    }

    component TextButton: Button { // dialogs and banners
        property string tip
        flat: true
        ToolTip.visible: hovered && tip !== ""
        ToolTip.delay: win.tipDelay
        ToolTip.text: tip
        Accessible.description: tip
    }

    component IconButton: ToolButton {
        implicitWidth: win.sp(48)
        implicitHeight: win.sp(48)
        property string tip
        Accessible.name: tip
        ToolTip.visible: hovered || visualFocus
        ToolTip.delay: win.tipDelay
        ToolTip.text: tip
    }

    component FocusRing: Rectangle {
        required property Item control
        anchors.fill: parent
        radius: height / 2
        visible: control.visualFocus
        color: "transparent"
        border.color: win.m3.primary
        border.width: 2
    }

    component SectionLabel: Label {
        Accessible.role: Accessible.Heading
        Layout.topMargin: 8
        Layout.leftMargin: 4
        color: win.m3.primary
        font.pixelSize: win.sp(14)
        font.weight: Font.Medium
    }

    // On Settings and About: the icon makes a section easy to spot. Matches Qroku's.
    component IconSectionLabel: RowLayout {
        id: section
        property string text
        property string name // of its icon
        spacing: 10
        Layout.topMargin: 8
        Layout.leftMargin: 4
        IconImage { source: "data/icons/" + section.name + ".svg"; sourceSize: Qt.size(win.sp(22), win.sp(22)); color: win.m3.primary }
        SectionLabel { text: section.text; font.pixelSize: win.sp(16); Layout.topMargin: 0; Layout.leftMargin: 0 }
    }

    // Label + subtitle on the left, control on the right; wraps beneath when tight.
    component SettingRow: GridLayout {
        property string title
        property string subtitle
        default property alias control: holder.data
        Component.onCompleted: {
            const c = holder.children[0]
            if (!c || c.text || c instanceof Row) return
            c.Accessible.name = Qt.binding(() => title)
            c.Accessible.description = Qt.binding(() => subtitle)
        }
        Layout.fillWidth: true
        columns: width - holder.implicitWidth < win.sp(160) ? 1 : 2
        columnSpacing: 16
        rowSpacing: 8
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Label { text: title; font.pixelSize: win.sp(16); Layout.fillWidth: true; wrapMode: Text.WordWrap }
            Label { text: subtitle; visible: text; color: win.m3.surfaceVariantInk; font.pixelSize: win.sp(14); Layout.fillWidth: true; wrapMode: Text.WordWrap }
        }
        Item { id: holder; implicitWidth: childrenRect.width; implicitHeight: childrenRect.height }
    }

    // M3 segmented pill button group.
    component Segmented: Item {
        id: seg
        property var options: []
        property var tips: []
        property int current: 0
        property bool fill: false
        signal picked(int index)
        Accessible.role: Accessible.Grouping
        implicitHeight: win.sp(40)
        implicitWidth: segRowAll.implicitWidth
        Row {
            id: segRowAll
            Repeater {
                model: seg.options
                delegate: AbstractButton {
                    id: segBtn
                    required property string modelData
                    required property int index
                    readonly property bool on: seg.current === index
                    readonly property color fill: on ? win.m3.secondaryContainer : win.m3.surfaceInk
                    readonly property real fillOpacity: on ? 1 : hovered ? 0.08 : 0
                    implicitHeight: win.sp(40)
                    width: seg.fill ? seg.width / seg.options.length : implicitWidth
                    implicitWidth: Math.max(win.sp(108), segRow.implicitWidth + 32)
                    onClicked: seg.picked(index)
                    ToolTip.visible: hovered && (seg.tips[index] ?? "") !== ""
                    ToolTip.delay: win.tipDelay
                    ToolTip.text: seg.tips[index] ?? ""
                    Accessible.description: ToolTip.text
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: modelData
                    Accessible.checkable: true
                    Accessible.checked: on
                    background: Item {
                        opacity: segBtn.fillOpacity
                        layer.enabled: opacity > 0 && opacity < 1
                        Rectangle { anchors.fill: parent; radius: height / 2; color: segBtn.fill }
                        Rectangle { visible: segBtn.index > 0; width: parent.width / 2; height: parent.height; color: segBtn.fill }
                        Rectangle { visible: segBtn.index < seg.options.length - 1; x: parent.width / 2; width: parent.width / 2; height: parent.height; color: segBtn.fill }
                    }
                    FocusRing { control: segBtn }
                    Rectangle { visible: segBtn.index > 0; width: 1; height: parent.height; color: win.m3.outline }
                    contentItem: Item {
                        Row {
                            id: segRow
                            anchors.centerIn: parent
                            spacing: 8
                            IconImage {
                                visible: segBtn.on
                                anchors.verticalCenter: parent.verticalCenter
                                source: "data/icons/Check_Icon.svg"
                                sourceSize: Qt.size(win.sp(18), win.sp(18))
                                color: win.m3.secondaryContainerInk
                            }
                            Label {
                                text: segBtn.modelData
                                font.pixelSize: win.sp(14)
                                font.weight: Font.Medium
                                color: segBtn.on ? win.m3.secondaryContainerInk : win.m3.surfaceInk
                            }
                        }
                    }
                }
            }
        }
        Rectangle { anchors.fill: parent; radius: height / 2; color: "transparent"; border.color: win.m3.outline }
    }

    // A/B toggle: raw microphone input vs processed voice with Koemori.
    component Compare: Segmented {
        fill: true
        options: [qsTr("Original"), qsTr("With FX")]
        tips: [qsTr("Raw microphone input without Koemori (Ctrl+E)"),
               qsTr("Your voice with the effects on (Ctrl+E)")]
        current: fx.enabled ? 1 : 0
        onPicked: (i) => fx.enabled = i === 1
        Accessible.name: qsTr("Compare")
    }

    // Wraps a Slider/Dial: click once to select it, then drag or scroll to change it.
    // Ctrl + drag / Ctrl + wheel = fine, 10x slower steps.
    // Never writes control.value (that would break its binding): emits adjusted() instead.
    component FineDrag: MouseArea {
        required property Item control // Slider or Dial
        property real span: 200        // px for the full range at normal speed
        property bool knob: false      // Dial: rotary drag (Ctrl = fine)
        signal adjusted(real value)
        property point start
        property real startVal
        readonly property bool vertical: control.orientation === undefined || control.orientation === Qt.Vertical
        anchors.fill: parent
        anchors.leftMargin: knob || !vertical ? 0 : -12
        anchors.rightMargin: knob || !vertical ? 0 : -12
        anchors.topMargin: knob || vertical ? 0 : -8
        anchors.bottomMargin: knob || vertical ? 0 : -8
        z: 100
        preventStealing: true
        function emitClamped(v) {
            if (control.stepSize > 0) v = Math.round(v / control.stepSize) * control.stepSize
            v = Math.max(Math.min(control.from, control.to), Math.min(Math.max(control.from, control.to), v))
            if (Math.abs(v - control.value) > 1e-9) adjusted(v)
        }
        readonly property bool isArmed: win.armed === control
        property bool selecting: false
        Rectangle {
            visible: parent.isArmed || control.visualFocus
            x: -parent.x - 6; y: -parent.y - 6
            width: control.width + 12; height: control.height + 12
            radius: parent.knob ? width / 2 : 12
            color: win.alpha(win.m3.primary, 0.08)
            border.color: win.m3.primary
            border.width: 2
        }
        onPressed: (m) => {
            if (!isArmed) {
                win.armed = control
                control.forceActiveFocus()
                selecting = true
                start = Qt.point(m.x, m.y)
                return
            }
            start = Qt.point(m.x, m.y)
            startVal = control.value
            last = start
            acc = control.value
        }
        property point last
        property real acc
        function knobMove(m, slow) {
            const cx = width / 2, cy = height / 2, range = control.to - control.from
            const near = Math.hypot(m.x - cx, m.y - cy) < 12 || Math.hypot(last.x - cx, last.y - cy) < 12
            let frac
            if (near) {
                frac = ((m.x - last.x) + (last.y - m.y)) / span
            } else {
                let da = Math.atan2(m.y - cy, m.x - cx) - Math.atan2(last.y - cy, last.x - cx)
                while (da > Math.PI) da -= 2 * Math.PI
                while (da <= -Math.PI) da += 2 * Math.PI
                frac = da / (1.5 * Math.PI)
            }
            last = Qt.point(m.x, m.y)
            acc = Math.max(Math.min(control.from, control.to), Math.min(Math.max(control.from, control.to), acc + frac * range / slow))
            emitClamped(acc)
        }
        onPositionChanged: (m) => {
            if (selecting) {
                const along = knob ? Math.hypot(m.x - start.x, m.y - start.y)
                                   : Math.abs(vertical ? m.y - start.y : m.x - start.x)
                if (along < 8) return
                selecting = false
                start = Qt.point(m.x, m.y)
                startVal = control.value
                last = start
                acc = control.value
                lastSlow = 0
            }
            const slow = (m.modifiers & Qt.ControlModifier) ? 10 : 1
            if (knob) { knobMove(m, slow); return }
            if (slow !== lastSlow) { lastSlow = slow; start = Qt.point(m.x, m.y); startVal = control.value }
            const d = vertical ? start.y - m.y : m.x - start.x
            emitClamped(startVal + d * (control.to - control.from) / (span * slow))
        }
        property int lastSlow: 0
        onReleased: { lastSlow = 0; selecting = false }
        onCanceled: { lastSlow = 0; selecting = false }
        onWheel: (w) => {
            if (!isArmed) { w.accepted = false; return }
            const r = control.to - control.from
            const fine = w.modifiers & Qt.ControlModifier
            emitClamped(control.value + w.angleDelta.y / 120 * Math.max(control.stepSize, r / (fine ? 240 : 48)))
        }
    }

    // Suzune-style rotary knob: value in the middle, unit below, name underneath.
    component Knob: ColumnLayout {
        id: knob
        property string label
        property string unit
        property string tip
        property real from: -12
        property real to: 12
        property real value
        property real step: 0.1
        property int decimals: 1
        property bool logScale: false
        property bool active: true
        property bool showToggle: false
        property bool showSign: false
        signal moved(real value)
        signal toggled(bool on)
        spacing: 6

        function shown() {
            const v = knob.logScale ? Math.exp(dial.value) : dial.value
            const t = v.toFixed(knob.decimals)
            return knob.showSign && v > 0 ? "+" + t : t
        }

        Dial {
            id: dial
            Layout.alignment: Qt.AlignHCenter
            implicitWidth: win.sp(96)
            implicitHeight: win.sp(96)
            opacity: knob.active ? 1 : 0.42
            Behavior on opacity { NumberAnimation { duration: 150 } }
            inputMode: Dial.Vertical
            from: knob.logScale ? Math.log(knob.from) : knob.from
            to: knob.logScale ? Math.log(knob.to) : knob.to
            stepSize: knob.logScale ? 0 : knob.step
            value: knob.logScale ? Math.log(Math.max(knob.from, knob.value)) : knob.value
            onMoved: knob.moved(knob.logScale ? Math.exp(value) : value)
            Accessible.name: knob.label
            Accessible.description: knob.shown() + " " + knob.unit
            ToolTip.visible: hovered && knob.tip !== ""
            ToolTip.delay: win.tipDelay
            ToolTip.text: knob.tip
            FineDrag { control: dial; knob: true; onAdjusted: (v) => knob.moved(knob.logScale ? Math.exp(v) : v) }
            Column {
                anchors.centerIn: parent
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: knob.shown()
                    font.pixelSize: win.sp(16)
                    font.weight: Font.Medium
                }
                Label {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: knob.unit
                    visible: text !== ""
                    color: win.m3.surfaceVariantInk
                    font.pixelSize: win.sp(11)
                }
            }
        }
        Label { // click the name to select the knob, like clicking the knob itself
            text: knob.label
            Layout.alignment: Qt.AlignHCenter
            color: win.armed === dial ? win.m3.primary : win.m3.surfaceVariantInk
            font.pixelSize: win.sp(12)
            font.weight: Font.Medium
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.armed = dial }
        }
        Toggle {
            visible: knob.showToggle
            Layout.alignment: Qt.AlignHCenter
            Layout.topMargin: -4
            checked: knob.active
            Accessible.name: knob.label
            onToggled: knob.toggled(checked)
        }
    }

    component SpectrumView: Canvas {
        id: specView
        property var caps: []
        function dropCaps() {
            caps = spectrum.bars.map((v, i) => {
                const c = caps[i]
                if (!c || v >= c.at) return { at: v, rest: 12, speed: 0 }
                if (c.rest > 0) return { at: c.at, rest: c.rest - 1, speed: 0 }
                return { at: Math.max(v, c.at - c.speed), rest: 0, speed: c.speed + 0.002 }
            })
        }
        onPaint: {
            const ctx = getContext("2d")
            ctx.reset()
            const all = spectrum.bars
            if (!all || !all.length) return
            const group = width / all.length < 18 ? 2 : 1
            const grouped = (list) => {
                const out = []
                for (let i = 0; i < list.length; i += group) out.push(Math.max(...list.slice(i, i + group)))
                return out
            }
            const bars = grouped(all)
            if (!bars.length) return
            const w = width / bars.length
            if (look.visualizerStyle === "wave") {
                const pts = [0, ...bars, 0], step = width / (pts.length - 1)
                for (const [size, color] of [[1, win.m3.secondaryContainer], [0.55, win.m3.primary]]) {
                    const y = (i, side) => height / 2 + side * (1 + pts[i] * size * (height / 2 - 1))
                    ctx.beginPath()
                    ctx.moveTo(0, height / 2)
                    for (let i = 1; i < pts.length - 1; ++i)
                        ctx.quadraticCurveTo(i * step, y(i, -1), (i + 0.5) * step, (y(i, -1) + y(i + 1, -1)) / 2)
                    ctx.lineTo(width, height / 2)
                    for (let i = pts.length - 2; i > 0; --i)
                        ctx.quadraticCurveTo(i * step, y(i, 1), (i - 0.5) * step, (y(i, 1) + y(i - 1, 1)) / 2)
                    ctx.closePath()
                    ctx.fillStyle = color
                    ctx.fill()
                }
                return
            }
            if (look.visualizerStyle === "dots") {
                const rows = Math.max(3, Math.floor(height / 13)), pitch = height / rows
                const d = Math.min(w, pitch) * 0.7, dw = Math.max(d, w * 0.64)
                for (let i = 0; i < bars.length; ++i) {
                    const lit = Math.round(bars[i] * rows)
                    for (let r = 0; r < rows; ++r) {
                        ctx.fillStyle = r < lit ? win.mix(win.m3.secondaryContainer, win.m3.primary, 0.45 + 0.55 * r / (rows - 1))
                                                : win.alpha(win.m3.secondaryContainer, 0.45)
                        ctx.beginPath()
                        ctx.roundedRect(i * w + (w - dw) / 2, height - (r + 0.5) * pitch - d / 2, dw, d, d / 2, d / 2)
                        ctx.fill()
                    }
                }
                return
            }
            if (look.visualizerStyle === "line") {
                const y = (i) => height - 2 - bars[i] * (height - 4)
                const curve = () => {
                    ctx.beginPath()
                    ctx.moveTo(2, y(0))
                    for (let i = 0; i < bars.length - 1; ++i)
                        ctx.quadraticCurveTo((i + 0.5) * w, y(i), (i + 1) * w, (y(i) + y(i + 1)) / 2)
                    ctx.lineTo(width - 2, y(bars.length - 1))
                }
                curve()
                ctx.lineTo(width - 2, height); ctx.lineTo(2, height); ctx.closePath()
                ctx.fillStyle = win.m3.secondaryContainer
                ctx.fill()
                curve()
                ctx.lineWidth = 4
                ctx.lineCap = ctx.lineJoin = "round"
                ctx.strokeStyle = win.m3.primary
                ctx.stroke()
                return
            }
            const mirror = look.visualizerStyle === "mirror"
            const bw = w * 0.64
            const tops = look.visualizerStyle === "peaks" ? grouped(caps.map(c => c.at)) : []
            const capRoom = tops.length ? 8 : 0
            for (let i = 0; i < bars.length; ++i) {
                const h = bw + bars[i] * (height - bw - capRoom)
                if (capRoom) {
                    ctx.fillStyle = win.m3.primary
                    ctx.beginPath()
                    ctx.roundedRect(i * w + (w - bw) / 2, (1 - tops[i]) * (height - bw - capRoom), bw, 4, 2, 2)
                    ctx.fill()
                }
                ctx.fillStyle = win.mix(win.m3.secondaryContainer, win.m3.primary, Math.min(1, bars[i] * 1.6))
                ctx.beginPath()
                ctx.roundedRect(i * w + (w - bw) / 2, mirror ? (height - h) / 2 : height - h, bw, h, bw / 2, bw / 2)
                ctx.fill()
            }
        }
        onWidthChanged: requestPaint()
        Connections { target: look; function onVisualizerStyleChanged() { specView.caps = []; specView.requestPaint() } }
        Connections { target: spectrum; function onBarsChanged() { if (look.visualizerStyle === "peaks") specView.dropCaps(); specView.requestPaint() } }
        readonly property string themeKey: win.m3.primary + win.m3.secondaryContainer
        onThemeKeyChanged: requestPaint()
    }

    // Material's own "off" colour is a fixed lavender: use the palette's.
    component Toggle: Switch {
        id: toggle
        Binding { target: toggle.indicator; property: "color"; value: win.m3.surfaceContainerHighest; when: !toggle.checked && toggle.enabled }
    }

    // Horizontal peak meter, -60 to 0 dBFS: amber above -6, red when it is about to clip.
    component LevelBar: RowLayout {
        id: bar
        property string label
        property real level: 0 // linear peak, 0..1
        property bool clipped: false
        property string tip
        readonly property real db: win.toDbfs(level)
        function at(v) { return Math.max(0, Math.min(1, 1 + v / 60)) }
        spacing: 12
        Accessible.role: Accessible.StaticText
        Accessible.name: label + " " + value.text
        Label {
            text: bar.label
            Layout.preferredWidth: win.sp(88)
            elide: Text.ElideRight
            color: win.m3.surfaceVariantInk
            font.pixelSize: win.sp(13)
        }
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: win.sp(12)
            radius: height / 2
            color: win.m3.surfaceContainerHighest
            Rectangle {
                width: bar.level > 0.001 ? Math.max(height, parent.width * bar.at(bar.db)) : 0
                height: parent.height
                radius: height / 2
                color: bar.clipped || bar.db > -0.5 ? win.m3.error
                     : bar.db > -6 ? (win.dark ? "#FFB951" : "#B26A00") : win.m3.primary
                Behavior on width { NumberAnimation { duration: 50 } }
                Behavior on color { ColorAnimation { duration: 150 } }
            }
        }
        Label {
            id: value
            Layout.preferredWidth: win.sp(48) // fixed: nothing shifts while the level moves
            horizontalAlignment: Text.AlignRight
            text: bar.clipped ? qsTr("Clip") : bar.db > -60 ? qsTr("%1 dB").arg(bar.db.toFixed(0)) : "—"
            color: bar.clipped ? win.m3.error : win.m3.surfaceVariantInk
            font.pixelSize: win.sp(12)
            font.weight: Font.Medium
        }
        HoverHandler { id: barHover }
        ToolTip.visible: barHover.hovered && bar.tip !== ""
        ToolTip.delay: win.tipDelay
        ToolTip.text: bar.tip
    }

    // The microphone itself: mute, level in and out, what to do about it, and a test take.
    component MicCard: Card {
        id: mic
        property real loudest: 0 // of the last few seconds
        readonly property real loudestDb: win.toDbfs(loudest)
        Timer {
            interval: 250; repeat: true; running: spectrum.active
            onTriggered: mic.loudest = Math.max(spectrum.peak, mic.loudest * 0.93)
        }
        ColumnLayout {
            anchors.fill: parent
            spacing: 14
            RowLayout {
                Layout.fillWidth: true
                spacing: 20
                RoundButton {
                    id: muteButton
                    readonly property color ink: fx.muted ? win.m3.errorInk : win.m3.primaryContainerInk
                    readonly property string tip: fx.muted ? qsTr("Unmute microphone (Ctrl+M)") : qsTr("Silence microphone output (Ctrl+M)")
                    implicitWidth: win.sp(72); implicitHeight: win.sp(72)
                    icon.source: fx.muted ? "data/icons/mic_off.svg" : "data/icons/mic.svg"
                    icon.width: win.sp(32); icon.height: win.sp(32)
                    icon.color: ink
                    onClicked: fx.muted = !fx.muted
                    Accessible.name: tip
                    ToolTip.visible: hovered || visualFocus
                    ToolTip.delay: win.tipDelay
                    ToolTip.text: tip
                    background: Rectangle {
                        radius: width / 2
                        color: fx.muted ? win.m3.error : win.m3.primaryContainer
                        Rectangle {
                            anchors.fill: parent
                            radius: parent.radius
                            color: muteButton.ink
                            opacity: muteButton.down ? 0.16 : muteButton.hovered ? 0.08 : 0
                        }
                        FocusRing { control: muteButton }
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    LevelBar {
                        Layout.fillWidth: true
                        label: qsTr("Microphone")
                        level: spectrum.peak
                        clipped: spectrum.clipped
                        tip: qsTr("What the microphone picks up. Loud words should peak between -24 and -6 dB.")
                    }
                    LevelBar {
                        Layout.fillWidth: true
                        label: qsTr("To apps")
                        level: (fx.enabled ? output : spectrum).peak
                        tip: qsTr("What recording apps get, after the effects.")
                    }
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                Label {
                    Layout.fillWidth: true
                    wrapMode: Text.WordWrap
                    font.pixelSize: win.sp(13)
                    color: spectrum.clipped || fx.muted ? win.m3.error : win.m3.surfaceVariantInk
                    text: !fx.deviceLabel ? qsTr("No microphone found: plug one in.")
                        : spectrum.clipped ? qsTr("Too loud: the microphone distorts before any effect can help. Turn its volume down.")
                        : fx.muted ? qsTr("Muted: apps hear silence.")
                        : mic.loudestDb < -55 ? qsTr("Say something to check your level.")
                        : mic.loudestDb < -32 ? qsTr("A bit quiet: come closer, or raise the microphone's volume.")
                        : mic.loudestDb > -6 ? qsTr("Nearly too loud: turn the microphone down a little.")
                        : qsTr("Good level.")
                }
                ActionButton {
                    visible: spectrum.clipped
                    kind: "danger"
                    text: qsTr("Lower mic volume")
                    tip: qsTr("Turn the microphone itself down by 12 dB")
                    onClicked: {
                        const percent = fx.lowerInputVolume()
                        if (percent) { spectrum.dealtWith(); mic.loudest = 0 }
                        win.toast(percent ? qsTr("Microphone volume is now %1%").arg(percent) : qsTr("Could not change the microphone's volume"))
                    }
                }
            }
            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: win.m3.outlineVariant }
            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Label { text: qsTr("Calibration"); font.pixelSize: win.sp(14); font.weight: Font.Medium }
                    Label {
                        text: calibration.step === "room" ? qsTr("Stay silent: listening to the room…")
                            : calibration.step === "voice" ? qsTr("Now speak as you normally do…")
                            : qsTr("Fits the effects to your voice and room, in about 10 seconds.")
                        color: calibration.step ? win.m3.primary : win.m3.surfaceVariantInk
                        font.pixelSize: win.sp(13)
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                    }
                    ProgressBar {
                        visible: calibration.step !== ""
                        Layout.fillWidth: true
                        value: calibration.progress
                        Accessible.name: qsTr("Calibration")
                    }
                }
                ActionButton {
                    text: calibration.step ? qsTr("Cancel") : qsTr("Calibrate")
                    kind: calibration.step ? "outline" : "tonal"
                    enabled: calibration.step !== "" || (fx.deviceLabel !== "" && !take.recording && !take.playing)
                    onClicked: calibration.step ? calibration.cancel() : calibration.start()
                    tip: qsTr("Sets gain, noise reduction, gate, auto gain and compressor. Ctrl+Z brings the old ones back.")
                }
                Connections {
                    target: calibration
                    function onFinished(problem) {
                        if (problem === "") {
                            let name = qsTr("My voice")
                            for (let i = 2; fx.presets.includes(name); ++i) name = qsTr("My voice") + " " + i
                            nameField.text = name
                            win.toast(qsTr("Calibrated. Save it as a preset to keep it."))
                            saveDialog.open()
                        } else {
                            win.toast(problem === "clipped" ? qsTr("Too loud: lower the microphone's volume, then calibrate again.")
                                    : problem === "voice" ? qsTr("Could not tell your voice from the room. Come closer or find a quieter spot, then try again.")
                                    : qsTr("The microphone stopped or changed. Try again."))
                        }
                    }
                }
            }
            Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: win.m3.outlineVariant }
            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    Label { text: qsTr("Voice test"); font.pixelSize: win.sp(14); font.weight: Font.Medium }
                    Label {
                        text: take.recording ? qsTr("Recording… %1 s").arg(take.seconds.toFixed(1))
                            : take.playing ? qsTr("Playing… %1 s").arg(take.seconds.toFixed(1))
                            : take.ready ? qsTr("Recorded %1 s").arg(take.seconds.toFixed(1))
                            : fx.enabled ? qsTr("Records what the FX produce.") : qsTr("FX are off: records the raw input.")
                        color: take.recording ? win.m3.error : win.m3.surfaceVariantInk
                        font.pixelSize: win.sp(13)
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                    }
                }
                ActionButton {
                    text: qsTr("Clear")
                    kind: "outline"
                    visible: take.ready && !take.recording && !take.playing
                    onClicked: take.clear()
                    tip: qsTr("Discard the recorded clip")
                }
                ActionButton {
                    text: qsTr("Play")
                    kind: "outline"
                    enabled: take.ready && !take.recording && !take.playing
                    onClicked: take.play()
                    tip: qsTr("Play back the recorded clip")
                }
                ActionButton {
                    text: take.recording ? qsTr("Stop") : qsTr("Record")
                    kind: take.recording ? "danger" : "tonal"
                    enabled: !take.playing && calibration.step === ""
                    onClicked: take.record()
                    tip: take.recording ? qsTr("Stop recording") : qsTr("Record a short test clip")
                }
            }
        }
    }

    // --------------------------------------------------------------- pages

    component VoicePage: Page {
        MicCard {}

        // Header row: matches Suzune's Equalizer action bar.
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            SectionLabel { text: qsTr("Effects"); Layout.fillWidth: true }
            IconButton {
                icon.source: "data/icons/undo.svg"
                icon.width: win.sp(24); icon.height: win.sp(24)
                enabled: fx.canUndo
                onClicked: fx.undo()
                tip: qsTr("Undo (Ctrl+Z)")
            }
            IconButton {
                icon.source: "data/icons/redo.svg"
                icon.width: win.sp(24); icon.height: win.sp(24)
                enabled: fx.canRedo
                onClicked: fx.redo()
                tip: qsTr("Redo (Ctrl+Shift+Z)")
            }
            ActionButton {
                visible: !fx.isBuiltin(fx.preset)
                enabled: fx.modified
                text: qsTr("Save")
                onClicked: if (fx.savePreset(fx.preset)) win.toast(qsTr("Saved \"%1\"").arg(fx.preset))
                tip: qsTr("Update \"%1\" with the current effects").arg(fx.preset)
            }
            ActionButton {
                text: qsTr("Save as…")
                tip: qsTr("Save the current voice effects as a new preset")
                icon.source: "data/icons/Add_Icon.svg"
                onClicked: { nameField.text = fx.isBuiltin(fx.preset) ? "" : fx.preset; saveDialog.open() }
            }
            ActionButton {
                kind: "outline"
                text: qsTr("Reset")
                enabled: fx.modified
                onClicked: fx.loadPreset(fx.preset)
                tip: qsTr("Undo your changes: back to \"%1\" as saved").arg(fx.presetTitle(fx.preset))
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 16
            Label {
                Layout.fillWidth: true
                Layout.leftMargin: 4
                wrapMode: Text.WordWrap
                color: win.m3.surfaceVariantInk
                font.pixelSize: win.sp(12)
                text: qsTr("Click a knob to select it, then drag or scroll (Ctrl = fine).")
            }
            Segmented {
                options: [qsTr("Simple"), qsTr("Advanced")]
                tips: [qsTr("Essential controls in one clean panel"),
                       qsTr("Every effect card including the full compressor")]
                current: shell.advanced ? 1 : 0
                onPicked: (i) => shell.advanced = i === 1
            }
        }

        // Simple mode: one card of rotary knobs, in the order the voice passes them.
        Card {
            visible: !shell.advanced
            ColumnLayout {
                anchors.fill: parent

                GridLayout {
                    Layout.alignment: Qt.AlignHCenter
                    columns: parent.width >= win.sp(820) ? 7 : parent.width >= win.sp(460) ? 4 : 3
                    uniformCellWidths: true
                    columnSpacing: 16
                    rowSpacing: 16

                    Knob {
                        Layout.alignment: Qt.AlignTop
                        label: qsTr("Gain"); unit: "dB"; from: -24; to: 24; step: 0.5; decimals: 1; showSign: true
                        value: fx.fx.gainDb
                        tip: qsTr("Input trim before the cleanup chain")
                        onMoved: (v) => fx.setFx("gainDb", v)
                    }
                    Knob {
                        Layout.alignment: Qt.AlignTop
                        label: qsTr("Auto gain"); unit: "dB"; from: -50; to: -6; step: 1; decimals: 0
                        showToggle: true
                        active: fx.fx.agc
                        value: fx.fx.agcDb
                        tip: qsTr("Smoothly keeps your speaking level near this target")
                        onMoved: (v) => fx.setFx("agcDb", v)
                        onToggled: (on) => fx.setFx("agc", on)
                    }
                    Knob {
                        Layout.alignment: Qt.AlignTop
                        label: qsTr("Noise reduction"); unit: "%"; from: 0; to: 100; step: 1; decimals: 0
                        showToggle: true
                        active: fx.fx.nr
                        value: Math.round(fx.fx.nrAmount * 100)
                        tip: qsTr("Suppresses steady background hiss, hum and fan noise")
                        onMoved: (v) => fx.setFx("nrAmount", v / 100)
                        onToggled: (on) => fx.setFx("nr", on)
                    }
                    Knob {
                        Layout.alignment: Qt.AlignTop
                        label: qsTr("Pitch"); unit: "st"; from: -12; to: 12; step: 0.5; decimals: 1; showSign: true
                        value: fx.fx.pitch
                        tip: qsTr("Voice changer: lower or higher, in semitones; 0 is your own voice")
                        onMoved: (v) => fx.setFx("pitch", v)
                    }
                    Knob {
                        Layout.alignment: Qt.AlignTop
                        label: qsTr("Noise gate"); unit: "dB"; from: -90; to: -20; step: 1; decimals: 0
                        showToggle: true
                        active: fx.fx.gate
                        value: fx.fx.gateDb
                        tip: qsTr("Mutes sound quieter than this threshold")
                        onMoved: (v) => fx.setFx("gateDb", v)
                        onToggled: (on) => fx.setFx("gate", on)
                    }
                    Knob {
                        Layout.alignment: Qt.AlignTop
                        label: qsTr("De-esser"); unit: "dB"; from: -50; to: -10; step: 1; decimals: 0
                        showToggle: true
                        active: fx.fx.deess
                        value: fx.fx.deessDb
                        tip: qsTr("Tames sharp 's' and 't' sibilance")
                        onMoved: (v) => fx.setFx("deessDb", v)
                        onToggled: (on) => fx.setFx("deess", on)
                    }
                    Knob {
                        Layout.alignment: Qt.AlignTop
                        label: qsTr("Limiter"); unit: "dB"; from: -12; to: 0; step: 0.5; decimals: 1
                        showToggle: true
                        active: fx.fx.limiter
                        value: fx.fx.limiterDb
                        tip: qsTr("Safety ceiling so loud peaks never clip")
                        onMoved: (v) => fx.setFx("limiterDb", v)
                        onToggled: (on) => fx.setFx("limiter", on)
                    }
                }
            }
        }

        // Advanced mode: grouped effect cards including the full compressor.
        GridLayout {
            visible: shell.advanced
            Layout.fillWidth: true
            columns: width > win.sp(640) ? 2 : 1
            uniformCellWidths: true
            columnSpacing: 12
            rowSpacing: 12

            Card {
                Layout.fillHeight: true
                ColumnLayout {
                    anchors.fill: parent
                    spacing: 12
                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: qsTr("Gain, Pitch & Limiter"); font.pixelSize: win.sp(15); font.weight: Font.Medium; Layout.fillWidth: true }
                    }
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 28
                        Knob {
                            Layout.alignment: Qt.AlignTop
                            label: qsTr("Gain"); unit: "dB"; from: -24; to: 24; step: 0.5; decimals: 1; showSign: true
                            value: fx.fx.gainDb
                            onMoved: (v) => fx.setFx("gainDb", v)
                        }
                        Knob {
                            Layout.alignment: Qt.AlignTop
                            label: qsTr("Pitch"); unit: "st"; from: -12; to: 12; step: 0.5; decimals: 1; showSign: true
                            value: fx.fx.pitch
                            onMoved: (v) => fx.setFx("pitch", v)
                        }
                        Knob {
                            Layout.alignment: Qt.AlignTop
                            label: qsTr("Limiter"); unit: "dB"; from: -12; to: 0; step: 0.5; decimals: 1
                            showToggle: true; active: fx.fx.limiter
                            value: fx.fx.limiterDb
                            onMoved: (v) => fx.setFx("limiterDb", v)
                            onToggled: (on) => fx.setFx("limiter", on)
                        }
                    }
                }
            }

            Card {
                Layout.fillHeight: true
                ColumnLayout {
                    anchors.fill: parent
                    spacing: 12
                    Label { text: qsTr("Noise cleanup"); font.pixelSize: win.sp(15); font.weight: Font.Medium }
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 28
                        Knob {
                            label: qsTr("Noise reduction"); unit: "%"; from: 0; to: 100; step: 1; decimals: 0
                            showToggle: true; active: fx.fx.nr
                            value: Math.round(fx.fx.nrAmount * 100)
                            onMoved: (v) => fx.setFx("nrAmount", v / 100)
                            onToggled: (on) => fx.setFx("nr", on)
                        }
                        Knob {
                            label: qsTr("Noise gate"); unit: "dB"; from: -90; to: -20; step: 1; decimals: 0
                            showToggle: true; active: fx.fx.gate
                            value: fx.fx.gateDb
                            onMoved: (v) => fx.setFx("gateDb", v)
                            onToggled: (on) => fx.setFx("gate", on)
                        }
                    }
                }
            }

            Card {
                Layout.fillHeight: true
                ColumnLayout {
                    anchors.fill: parent
                    spacing: 12
                    Label { text: qsTr("Auto gain & De-esser"); font.pixelSize: win.sp(15); font.weight: Font.Medium }
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 28
                        Knob {
                            label: qsTr("Auto gain"); unit: "dB"; from: -50; to: -6; step: 1; decimals: 0
                            showToggle: true; active: fx.fx.agc
                            value: fx.fx.agcDb
                            onMoved: (v) => fx.setFx("agcDb", v)
                            onToggled: (on) => fx.setFx("agc", on)
                        }
                        Knob {
                            label: qsTr("De-esser"); unit: "dB"; from: -50; to: -10; step: 1; decimals: 0
                            showToggle: true; active: fx.fx.deess
                            value: fx.fx.deessDb
                            onMoved: (v) => fx.setFx("deessDb", v)
                            onToggled: (on) => fx.setFx("deess", on)
                        }
                    }
                }
            }

            Card {
                Layout.fillHeight: true
                ColumnLayout {
                    anchors.fill: parent
                    spacing: 12
                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: qsTr("Compressor"); font.pixelSize: win.sp(15); font.weight: Font.Medium; Layout.fillWidth: true }
                        Toggle {
                            checked: fx.fx.comp
                            onToggled: fx.setFx("comp", checked)
                        }
                    }
                    GridLayout {
                        Layout.alignment: Qt.AlignHCenter
                        columns: 2
                        columnSpacing: 28
                        rowSpacing: 14
                        opacity: fx.fx.comp ? 1 : 0.42
                        Behavior on opacity { NumberAnimation { duration: 150 } }
                        Knob {
                            label: qsTr("Threshold"); unit: "dB"; from: -60; to: 0; step: 1; decimals: 0
                            value: fx.fx.compDb
                            onMoved: (v) => fx.setFx("compDb", v)
                        }
                        Knob {
                            label: qsTr("Ratio"); unit: ":1"; from: 1; to: 10; step: 0.1; decimals: 1
                            value: fx.fx.compRatio
                            onMoved: (v) => fx.setFx("compRatio", v)
                        }
                        Knob {
                            label: qsTr("Attack"); unit: "ms"; from: 1; to: 200; step: 1; decimals: 0
                            value: fx.fx.compAtk
                            onMoved: (v) => fx.setFx("compAtk", v)
                        }
                        Knob {
                            label: qsTr("Release"); unit: "ms"; from: 20; to: 1000; step: 10; decimals: 0
                            value: fx.fx.compRel
                            onMoved: (v) => fx.setFx("compRel", v)
                        }
                    }
                }
            }
        }
    }

    // Presets: mirrors Suzune's PresetsPage 1:1.
    component PresetsPage: Page {
        GridLayout {
            Layout.fillWidth: true
            columns: width > win.sp(520) ? 3 : 1
            uniformCellWidths: true
            columnSpacing: 8; rowSpacing: 8
            ActionButton {
                Layout.fillWidth: true
                text: qsTr("Save as…")
                tip: qsTr("Save the current voice effects as a new preset")
                icon.source: "data/icons/Add_Icon.svg"
                onClicked: { nameField.text = fx.isBuiltin(fx.preset) ? "" : fx.preset; saveDialog.open() }
            }
            ActionButton {
                Layout.fillWidth: true
                kind: "outline"
                text: qsTr("Import file…")
                tip: qsTr("Import a Koemori preset file")
                icon.source: "data/icons/file_open.svg"
                onClicked: importDialog.open()
            }
            ActionButton {
                Layout.fillWidth: true
                kind: "outline"
                text: qsTr("Export")
                tip: qsTr("Save the current preset as a JSON file")
                icon.source: "data/icons/ios_share.svg"
                onClicked: exportDialog.open()
            }
        }

        Label {
            Layout.fillWidth: true
            Layout.leftMargin: 4
            wrapMode: Text.WordWrap
            color: win.m3.surfaceVariantInk
            font.pixelSize: win.sp(12)
            text: qsTr("Import reads Koemori preset files (.json) containing your noise reduction, gate, de-esser, compressor, AGC, limiter and gain settings.")
        }

        // Groups: pinned first (in pin order), then shipped presets, then the user's own.
        Repeater {
            model: ["pinned", "builtin", "user"]
            delegate: ColumnLayout {
                id: group
                required property string modelData
                readonly property bool builtinGroup: modelData === "builtin"
                property bool expanded: false
                readonly property int collapsedCount: 6
                readonly property var all: modelData === "pinned" ? fx.pinned
                    : fx.presets.filter(n => fx.isBuiltin(n) === builtinGroup && !fx.pinned.includes(n))
                readonly property var shown: builtinGroup && !expanded
                    ? all.filter((n, i) => i < collapsedCount || n === fx.preset) : all
                visible: modelData !== "pinned" || all.length > 0
                Layout.fillWidth: true
                spacing: 8
                RowLayout {
                    Layout.fillWidth: true
                    SectionLabel {
                        Layout.fillWidth: true
                        text: group.modelData === "pinned" ? qsTr("Pinned")
                            : group.builtinGroup ? qsTr("Built-in") : qsTr("Your presets")
                    }
                    ActionButton {
                        kind: "outline"
                        visible: group.builtinGroup && group.all.length > group.collapsedCount
                        text: group.expanded ? qsTr("Less") : qsTr("More (%1)").arg(group.all.length - group.shown.length)
                        tip: group.expanded ? qsTr("Show fewer presets") : qsTr("Show all built-in presets")
                        onClicked: group.expanded = !group.expanded
                    }
                }
                Label {
                    visible: group.modelData === "user" && group.all.length === 0 && !fx.presets.some(n => !fx.isBuiltin(n))
                    text: qsTr("Nothing here yet. Save your current voice chain or import a preset file.")
                    color: win.m3.surfaceVariantInk
                    font.pixelSize: win.sp(14)
                    wrapMode: Text.WordWrap
                    Layout.fillWidth: true
                }
                GridLayout {
                    Layout.fillWidth: true
                    columns: Math.max(1, Math.floor(width / win.sp(250)))
                    uniformCellWidths: true
                    columnSpacing: 8
                    rowSpacing: 8

                    Repeater {
                        model: group.shown
                        delegate: ItemDelegate {
                            id: row
                            required property string modelData
                            readonly property bool active: modelData === fx.preset
                            readonly property bool builtin: fx.isBuiltin(modelData)
                            readonly property bool isPinned: fx.pinned.includes(modelData)
                            readonly property var badges: win.fxBadges((fx.presets, fx.presetFx(modelData)))
                            Layout.fillWidth: true
                            implicitHeight: win.sp(150) // room for two rows of badges
                            topPadding: 14
                            bottomPadding: 12
                            leftPadding: 16
                            rightPadding: builtin ? win.sp(48) + 4 : win.sp(84) + 4
                            focusPolicy: Qt.StrongFocus
                            onClicked: fx.loadPreset(modelData)
                            Accessible.name: title.text
                            Accessible.description: about.text
                            ToolTip.visible: hovered && (title.truncated || about.truncated)
                            ToolTip.delay: win.tipDelay
                            ToolTip.text: title.text + "\n" + about.text
                            Accessible.checkable: true
                            Accessible.checked: active
                            background: Rectangle {
                                radius: 12
                                color: row.active ? win.m3.secondaryContainer
                                                  : row.hovered ? win.m3.surfaceContainerHigh : win.m3.surfaceContainer
                                FocusRing { control: row; radius: 12 }
                            }
                            contentItem: ColumnLayout {
                                spacing: 10
                                RowLayout {
                                    spacing: 12
                                    IconImage {
                                        source: row.active ? "data/icons/Check_Icon.svg" : row.builtin ? "data/icons/star_fill.svg" : "data/icons/tune.svg"
                                        sourceSize: Qt.size(win.sp(20), win.sp(20))
                                        color: row.active ? win.m3.secondaryContainerInk : win.m3.surfaceVariantInk
                                    }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 2
                                        Label {
                                            id: title
                                            text: fx.presetTitle(row.modelData)
                                            color: row.active ? win.m3.secondaryContainerInk : win.m3.surfaceInk
                                            font.pixelSize: win.sp(16)
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                        }
                                        Label {
                                            id: about
                                            text: ((fx.presets, fx.presetHint(row.modelData)) || (row.builtin ? qsTr("Built-in") : qsTr("Your preset")))
                                                  + (row.isPinned ? qsTr(" · pinned") : "")
                                                  + (row.active && fx.modified ? qsTr(" · modified") : "")
                                            color: win.m3.surfaceVariantInk
                                            font.pixelSize: win.sp(12)
                                            Layout.fillWidth: true
                                            elide: Text.ElideRight
                                        }
                                    }
                                }
                                Item { Layout.fillHeight: true }
                                // Subtle active-effect summary strip (matches Suzune's mini graph area).
                                Flow {
                                    Layout.fillWidth: true
                                    Layout.rightMargin: 16 - row.rightPadding
                                    spacing: 6
                                    Repeater {
                                        model: row.badges.length > 0 ? row.badges : [qsTr("Bypass")]
                                        delegate: Rectangle {
                                            required property string modelData
                                            implicitWidth: chipText.implicitWidth + 14
                                            implicitHeight: win.sp(22)
                                            radius: height / 2
                                            color: row.active ? win.alpha(win.m3.secondaryContainerInk, 0.14)
                                                              : win.alpha(win.m3.primary, 0.12)
                                            Label {
                                                id: chipText
                                                anchors.centerIn: parent
                                                text: modelData
                                                font.pixelSize: win.sp(11)
                                                font.weight: Font.Medium
                                                color: row.active ? win.m3.secondaryContainerInk : win.m3.primary
                                            }
                                        }
                                    }
                                }
                            }
                            IconButton {
                                anchors.right: parent.right
                                anchors.rightMargin: row.builtin ? 4 : win.sp(36) + 4
                                anchors.top: parent.top
                                anchors.topMargin: 8
                                icon.source: "data/icons/push_pin.svg"
                                icon.width: win.sp(18); icon.height: win.sp(18)
                                icon.color: row.isPinned ? win.m3.primary : win.m3.surfaceVariantInk
                                opacity: row.isPinned || row.hovered || hovered ? 1 : 0.45
                                onClicked: fx.setPinned(row.modelData, !row.isPinned)
                                tip: row.isPinned ? qsTr("Unpin") : qsTr("Pin to top")
                                Accessible.description: title.text
                            }
                            IconButton {
                                visible: !row.builtin
                                anchors.right: parent.right
                                anchors.rightMargin: 4
                                anchors.top: parent.top
                                anchors.topMargin: 8
                                icon.source: "data/icons/more_vert.svg"
                                icon.width: win.sp(18); icon.height: win.sp(18)
                                icon.color: win.m3.surfaceVariantInk
                                tip: qsTr("Edit or delete")
                                Accessible.description: title.text
                                onClicked: presetMenu.open()
                                Menu {
                                    id: presetMenu
                                    y: parent.height
                                    x: parent.width - width
                                    MenuItem {
                                        implicitHeight: win.sp(48)
                                        text: qsTr("Edit…")
                                        icon.source: "data/icons/edit.svg"
                                        icon.width: win.sp(18); icon.height: win.sp(18)
                                        onTriggered: renameDialog.ask(row.modelData)
                                    }
                                    MenuItem {
                                        implicitHeight: win.sp(48)
                                        text: qsTr("Delete")
                                        icon.source: "data/icons/White_Trash.svg"
                                        icon.width: win.sp(18); icon.height: win.sp(18)
                                        onTriggered: { deleteDialog.target = row.modelData; deleteDialog.open() }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Apps recording right now: volume, mute, and "Bypass" (skip the FX).
    component AppsPage: Page {
        SectionLabel { text: qsTr("Recording apps") }
        Label {
            visible: apps.ids.length === 0
            text: fx.enabled ? qsTr("No app is recording right now.")
                             : qsTr("Turn on Koemori to see recording apps.")
            color: win.m3.surfaceVariantInk
            font.pixelSize: win.sp(14)
        }
        Repeater {
            model: apps
            delegate: Card {
                id: app
                required property string key
                required property string name
                required property string detail
                required property var icon
                required property double volume
                required property bool muted
                required property bool bypassed
                Layout.fillWidth: true
                ColumnLayout {
                    anchors.fill: parent
                    spacing: 8
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 12
                        Image {
                            id: appIcon
                            Layout.preferredWidth: win.sp(40); Layout.preferredHeight: win.sp(40)
                            visible: status === Image.Ready && source.toString() !== ""
                            source: (app.icon !== undefined && app.icon !== null) ? app.icon : ""
                            sourceSize: Qt.size(win.sp(80), win.sp(80))
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            asynchronous: true
                        }
                        Rectangle { // no icon found anywhere: first letter
                            visible: !appIcon.visible
                            width: win.sp(40); height: width; radius: width / 2
                            color: win.m3.secondaryContainer
                            Label {
                                anchors.centerIn: parent
                                text: (app.name || "?").charAt(0).toUpperCase()
                                color: win.m3.secondaryContainerInk
                                font.pixelSize: win.sp(18)
                                font.weight: Font.Medium
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Label { text: app.name; font.pixelSize: win.sp(16); font.weight: Font.Medium; Layout.fillWidth: true; wrapMode: Text.WordWrap; maximumLineCount: 2 }
                            Label { text: app.detail; visible: text !== ""; color: win.m3.surfaceVariantInk; font.pixelSize: win.sp(12); Layout.fillWidth: true; wrapMode: Text.WordWrap; maximumLineCount: 2 }
                        }
                        CheckBox {
                            Layout.alignment: Qt.AlignTop
                            text: qsTr("Bypass")
                            Accessible.description: app.name
                            checked: app.bypassed
                            onToggled: apps.setBypassed(app.key, checked)
                            ToolTip.visible: hovered
                            ToolTip.delay: win.tipDelay
                            ToolTip.text: qsTr("Send this app the raw microphone input without effects")
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        IconButton {
                            icon.source: app.muted ? "data/icons/mic_off.svg" : "data/icons/mic.svg"
                            icon.width: win.sp(18); icon.height: win.sp(18)
                            icon.color: app.muted ? win.m3.surfaceVariantInk : win.m3.primary
                            opacity: app.muted ? 0.5 : 1
                            onClicked: apps.setMuted(app.key, !app.muted)
                            tip: app.muted ? qsTr("Unmute") : qsTr("Mute")
                            Accessible.description: app.name
                        }
                        Slider {
                            id: vol
                            Layout.fillWidth: true
                            from: 0; to: 150; stepSize: 1
                            onMoved: apps.setVolume(app.key, value)
                            Accessible.name: qsTr("Volume")
                            Accessible.description: app.name + ", " + Math.round(value) + " %"
                            Binding on value { value: Math.round(app.volume); when: !vol.pressed; restoreMode: Binding.RestoreNone }
                            FineDrag { control: vol; span: vol.width; onAdjusted: (v) => apps.setVolume(app.key, v) }
                        }
                        Label {
                            text: Math.round(vol.value) + " %"
                            font.pixelSize: win.sp(13)
                            Layout.preferredWidth: win.sp(48)
                            horizontalAlignment: Text.AlignRight
                        }
                    }
                }
            }
        }
    }

    // Settings: mirrors Suzune's SettingsPage 1:1.
    component SettingsPage: Page {
        IconSectionLabel { name: "mic"; text: qsTr("Microphone") }
        Card {
            ColumnLayout {
                anchors.fill: parent
                spacing: 20
                SettingRow {
                    title: qsTr("Enable voice effects")
                    subtitle: qsTr("Routes your microphone through Koemori (%1).").arg(fx.backend)
                    Toggle {
                        checked: fx.enabled
                        onToggled: {
                            fx.enabled = checked
                            if (checked && !fx.enabled) win.toast(qsTr("Could not start voice effects"))
                        }
                    }
                }
                SettingRow {
                    title: qsTr("Input device")
                    subtitle: qsTr("Automatic follows the system default. Each microphone keeps its own preset and settings.")
                    ComboBox {
                        width: win.sp(320)
                        font.pixelSize: win.sp(16)
                        textRole: "label"
                        valueRole: "source"
                        model: [{label: qsTr("Automatic"), source: ""}].concat(
                                   fx.devices.map(d => ({label: d.label + " (" + win.kindName(d.kind) + ")", source: d.source}))
                                   .filter((d, i, all) => all.findIndex(o => o.source === d.source) === i))
                        currentIndex: Math.max(0, model.findIndex(d => d.source === fx.source))
                        onActivated: fx.source = currentValue
                    }
                }
                SettingRow {
                    title: qsTr("Mute microphone")
                    subtitle: qsTr("Silences the processed output without turning off the chain.")
                    Toggle {
                        checked: fx.muted
                        onToggled: fx.muted = checked
                    }
                }
                SettingRow {
                    title: qsTr("Show Koemori devices")
                    subtitle: qsTr("Show internal Koemori nodes (capture/monitor) in the input list.")
                    Toggle {
                        checked: fx.showInternalDevices
                        onToggled: fx.showInternalDevices = checked
                    }
                }
            }
        }

        IconSectionLabel { name: "palette"; text: qsTr("Appearance") }
        Card {
            ColumnLayout {
                anchors.fill: parent
                spacing: 20
                SettingRow {
                    title: qsTr("Language")
                    subtitle: qsTr("Koemori restarts to change it, so microphone audio pauses for a moment.")
                    ComboBox {
                        width: win.sp(320)
                        font.pixelSize: win.sp(16)
                        textRole: "label"
                        valueRole: "code"
                        model: [{label: qsTr("Same as the system"), code: "system"}, {label: "English", code: "en"},
                                {label: "Bahasa Indonesia", code: "id"}, {label: "日本語", code: "ja"}, {label: "简体中文", code: "zh_CN"},
                                {label: "繁體中文", code: "zh_HK"}, {label: "繁體中文（台灣）", code: "zh_TW"}]
                        currentIndex: Math.max(0, model.findIndex(l => l.code === shell.language))
                        onActivated: shell.language = currentValue
                    }
                }
                SettingRow {
                    title: qsTr("Font")
                    subtitle: shell.systemFont ? qsTr("Using your system font (%1).").arg(shell.systemFontFamily)
                                               : qsTr("Roboto, the Material default.")
                    Segmented {
                        options: [qsTr("Roboto"), qsTr("System")]
                        tips: [qsTr("The font that comes with Koemori"),
                               qsTr("The font your desktop uses")]
                        current: shell.systemFont ? 1 : 0
                        onPicked: (i) => shell.systemFont = i === 1
                    }
                }
                SettingRow {
                    title: qsTr("Theme")
                    subtitle: win.desktopColors ? qsTr("Uses your desktop's colour scheme: background, text and accent.")
                            : look.theme === "system" ? qsTr("Follows your desktop's light or dark setting.")
                            : qsTr("Colours are built from the accent below.")
                    Segmented {
                        readonly property var values: ["desktop", "system", "light", "dark"]
                        options: [qsTr("Desktop colours"), qsTr("System"), qsTr("Light"), qsTr("Dark")]
                        tips: [qsTr("Uses your desktop's colour scheme: background, text and accent."),
                               qsTr("Follows your desktop's light or dark setting."),
                               qsTr("Always light"),
                               qsTr("Always dark")]
                        current: values.indexOf(look.theme)
                        onPicked: (i) => look.theme = values[i]
                    }
                }
                ColumnLayout {
                    visible: !win.desktopColors
                    Layout.fillWidth: true
                    spacing: 10
                    Label { text: qsTr("Accent colour"); font.pixelSize: win.sp(16) }
                    Label {
                        Layout.fillWidth: true
                        wrapMode: Text.WordWrap
                        text: qsTr("The whole palette follows its hue; brightness is tuned for readable contrast.")
                        color: win.m3.surfaceVariantInk
                        font.pixelSize: win.sp(12)
                    }
                    Flow {
                        Layout.fillWidth: true
                        spacing: 10
                        Repeater {
                            id: swatches
                            model: ["system", 143, 175, 205, 230, 262, 295, 330, 355, 22, 45]
                            readonly property var names: ({143: qsTr("Green"), 175: qsTr("Teal"), 205: qsTr("Light blue"), 230: qsTr("Blue"),
                                262: qsTr("Violet"), 295: qsTr("Purple"), 330: qsTr("Pink"), 355: qsTr("Red"), 22: qsTr("Orange"), 45: qsTr("Yellow")})
                            delegate: AbstractButton {
                                id: sw
                                required property var modelData
                                readonly property bool isSystem: modelData === "system"
                                readonly property color swatch: isSystem ? sysPalette.highlight : Qt.hsla(modelData / 360, 0.5, 0.7, 1)
                                readonly property bool picked: isSystem ? look.accent === "system"
                                    : look.accent !== "system" && Math.abs(Qt.color(look.accent).hslHue * 360 - modelData) < 1
                                implicitWidth: win.sp(36); implicitHeight: win.sp(36) + 12
                                topInset: 6; bottomInset: 6
                                onClicked: look.accent = isSystem ? "system" : String(swatch)
                                ToolTip.visible: hovered
                                ToolTip.delay: win.tipDelay
                                ToolTip.text: isSystem ? qsTr("System accent") : swatches.names[modelData]
                                Accessible.role: Accessible.RadioButton
                                Accessible.name: ToolTip.text
                                Accessible.checkable: true
                                Accessible.checked: picked
                                contentItem: Item {}
                                background: Rectangle {
                                    radius: width / 2
                                    color: sw.swatch
                                    border.color: sw.picked ? win.m3.surfaceInk : (sw.isSystem ? win.m3.outline : "transparent")
                                    border.width: sw.picked ? 3 : 1
                                    FocusRing { control: sw; anchors.margins: -4 }
                                    Label {
                                        anchors.centerIn: parent
                                        visible: sw.isSystem
                                        text: "A"
                                        font.pixelSize: win.sp(14)
                                        font.weight: Font.Bold
                                        color: sw.swatch.hslLightness > 0.6 ? "#000000" : "#FFFFFF"
                                    }
                                }
                            }
                        }
                        ActionButton {
                            kind: "outline"
                            text: qsTr("Custom…")
                            tip: qsTr("Pick any accent colour")
                            onClicked: { accentDialog.selectedColor = win.seed; accentDialog.open() }
                        }
                    }
                    ColorDialog {
                        id: accentDialog
                        title: qsTr("Accent colour")
                        onAccepted: look.accent = String(selectedColor)
                    }
                }
                SettingRow {
                    title: qsTr("Spectrum visualizer")
                    subtitle: qsTr("Shows your microphone input spectrum. Only runs while the window is visible.")
                    Toggle { checked: shell.visualizer; onToggled: shell.visualizer = checked }
                }
                SettingRow {
                    visible: shell.visualizer
                    title: qsTr("Visualizer style")
                    subtitle: qsTr("How the spectrum bars are drawn.")
                    ComboBox {
                        width: win.sp(240)
                        font.pixelSize: win.sp(16)
                        textRole: "label"
                        valueRole: "style"
                        model: [{label: qsTr("Bars"), style: "bars"}, {label: qsTr("Bars with peaks"), style: "peaks"},
                                {label: qsTr("Mirror"), style: "mirror"}, {label: qsTr("Dots"), style: "dots"},
                                {label: qsTr("Line"), style: "line"}, {label: qsTr("Wave"), style: "wave"}]
                        currentIndex: Math.max(0, model.findIndex(d => d.style === look.visualizerStyle))
                        onActivated: look.visualizerStyle = currentValue
                        leftPadding: win.sp(20) + 12
                        IconImage {
                            x: 16
                            anchors.verticalCenter: parent.verticalCenter
                            source: "data/icons/viz_" + look.visualizerStyle + ".svg"
                            sourceSize: Qt.size(win.sp(20), win.sp(20))
                            color: win.m3.primary
                        }
                        delegate: ItemDelegate {
                            required property var modelData
                            width: ListView.view ? ListView.view.width : win.sp(240)
                            highlighted: ListView.isCurrentItem
                            text: modelData.label
                            font.pixelSize: win.sp(14)
                            icon.source: "data/icons/viz_" + modelData.style + ".svg"
                            icon.width: win.sp(20); icon.height: win.sp(20)
                            icon.color: highlighted ? win.m3.primary : win.m3.surfaceVariantInk
                        }
                    }
                }
            }
        }

        IconSectionLabel { name: "desktop_windows"; text: qsTr("Application") }
        Card {
            ColumnLayout {
                anchors.fill: parent
                spacing: 20
                SettingRow {
                    title: qsTr("Start on login")
                    subtitle: qsTr("Starts in the background so your voice effects are always ready.")
                    Toggle { checked: shell.autostart; onToggled: shell.autostart = checked }
                }
                SettingRow {
                    title: qsTr("Keep running in the system tray")
                    subtitle: shell.trayAvailable ? qsTr("Closing the window keeps voice effects running.")
                                                  : qsTr("No system tray found on this desktop.")
                    Toggle { enabled: shell.trayAvailable; checked: shell.tray; onToggled: shell.tray = checked }
                }
                SettingRow {
                    title: qsTr("Backup")
                    subtitle: qsTr("All settings and your own presets in one file, to keep safe or take to another computer.")
                    Row {
                        spacing: 8
                        ActionButton {
                            kind: "outline"
                            text: qsTr("Back up…")
                            tip: qsTr("Save your settings and presets to a file")
                            onClicked: backupDialog.open()
                        }
                        ActionButton {
                            kind: "outline"
                            text: qsTr("Restore…")
                            tip: qsTr("Bring back settings and presets from a backup")
                            onClicked: restoreFile.open()
                        }
                    }
                }
            }
        }
    }

    // About: mirrors Suzune's AboutPage 1:1.
    component AboutPage: Page {
        Card {
            Layout.fillWidth: true
            ColumnLayout {
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: 6
                Image {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 8
                    source: "data/koemori.svg"
                    sourceSize: Qt.size(win.sp(96), win.sp(96))
                }
                Label {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 6
                    text: "Koemori Purevoice"
                    font.pixelSize: win.sp(28)
                }
                Tagline {
                    Layout.alignment: Qt.AlignHCenter
                    font.pixelSize: win.sp(15)
                }
                Rectangle { // version chip
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 6
                    implicitWidth: verLabel.implicitWidth + 24
                    implicitHeight: win.sp(28)
                    radius: height / 2
                    color: win.m3.secondaryContainer
                    Label {
                        id: verLabel
                        anchors.centerIn: parent
                        text: shell.version
                        color: win.m3.secondaryContainerInk
                        font.pixelSize: win.sp(13)
                        font.weight: Font.Medium
                    }
                }
                Label {
                    Layout.fillWidth: true
                    Layout.topMargin: 8
                    Layout.leftMargin: 24
                    Layout.rightMargin: 24
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: qsTr("Voice effects for your microphone on Linux: noise reduction, gate, de-esser, compression, auto gain and safety limiting.")
                    color: win.m3.surfaceVariantInk
                    font.pixelSize: win.sp(14)
                }
                Label {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.topMargin: 4
                    text: qsTr("Developed by <b>%1</b>").arg("Anifyuli")
                    textFormat: Text.StyledText
                    font.pixelSize: win.sp(14)
                }
                Label {
                    readonly property var v: {
                        const m = {}
                        for (const i of shell.techStack) m[i.name] = i.version
                        return m
                    }
                    Layout.alignment: Qt.AlignHCenter
                    Layout.bottomMargin: 8
                    text: v.PipeWire ? qsTr("Built with Qt %1 and PipeWire %2").arg(v.Qt).arg(v.PipeWire)
                                     : qsTr("Built with Qt %1").arg(v.Qt)
                    color: win.m3.surfaceVariantInk
                    font.pixelSize: win.sp(12)
                }
                RowLayout {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.bottomMargin: 8
                    spacing: 8
                    ActionButton {
                        kind: "outline"
                        text: qsTr("What's new")
                        tip: qsTr("See what changed in each version")
                        icon.source: "data/icons/info.svg"
                        onClicked: changelogDialog.open()
                    }
                    ActionButton {
                        kind: "outline"
                        text: qsTr("Guide")
                        tip: qsTr("Set up your microphone in three steps")
                        onClicked: guide.start()
                    }
                    ActionButton {
                        kind: "outline"
                        text: qsTr("GitHub")
                        icon.source: "data/icons/github.svg"
                        onClicked: Qt.openUrlExternally("https://github.com/Anifyuli/koemori")
                        tip: "github.com/Anifyuli/koemori"
                    }
                }
            }
        }

        IconSectionLabel { name: "hard_drive"; text: qsTr("System") }
        Card {
            ColumnLayout {
                anchors.fill: parent
                spacing: 16
                SettingRow { title: qsTr("Audio server"); subtitle: fx.backend }
                SettingRow { title: qsTr("Input in use"); subtitle: fx.deviceLabel || qsTr("None") }
                SettingRow { title: qsTr("Command line"); subtitle: qsTr("Run \"koemori help\" for presets, effects and device control from a terminal.") }
                SettingRow {
                    title: qsTr("Technical details")
                    subtitle: qsTr("Versions of Qt, PipeWire, the compiler and your system, to paste into a bug report.")
                    ActionButton {
                        kind: "outline"
                        text: qsTr("Copy")
                        tip: qsTr("Copy the versions to the clipboard")
                        onClicked: {
                            shell.copyText(["Koemori Purevoice " + shell.version, "Audio server: " + fx.backend]
                                           .concat(shell.techStack.map(i => i.name + ": " + i.version)).join("\n"))
                            win.toast(qsTr("Technical details copied"))
                        }
                    }
                }
            }
        }

        IconSectionLabel { name: "star"; text: qsTr("Credits") }
        Card {
            ColumnLayout {
                anchors.fill: parent
                spacing: 16
                SettingRow { title: qsTr("Icons"); subtitle: qsTr("Google Material Icons & Material Symbols — Apache License 2.0") }
                SettingRow { title: qsTr("Font"); subtitle: qsTr("Roboto — SIL Open Font License 1.1") }
                SettingRow { title: qsTr("Inspired by"); subtitle: qsTr("Suzune Simpletune and EasyEffects") }
            }
        }
    }

    // ------------------------------------------------------------- dialogs

    ModalDialog {
        id: saveDialog
        title: qsTr("Save preset")
        anchors.centerIn: parent
        standardButtons: Dialog.Save | Dialog.Cancel
        TextField {
            id: nameField
            implicitWidth: win.sp(320)
            font.pixelSize: win.sp(16)
            placeholderText: qsTr("Preset name")
            Accessible.name: placeholderText
            onAccepted: if (text.trim() !== "") saveDialog.accept()
        }
        onOpened: nameField.forceActiveFocus()
        Component.onCompleted: {
            standardButton(Dialog.Save).enabled = Qt.binding(() => nameField.text.trim() !== "")
            win.setTip(standardButton(Dialog.Save), qsTr("Save"), qsTr("Save the current voice effects as a new preset"))
            win.setTip(standardButton(Dialog.Cancel), qsTr("Cancel"), qsTr("Close without changing anything"))
        }
        onAccepted: if (!fx.savePreset(nameField.text)) win.toast(qsTr("Invalid name, or it belongs to a built-in preset"))
                    else win.toast(qsTr("Saved \"%1\"").arg(nameField.text.trim()))
    }

    // First start (and About > Guide): microphone, preset, test.
    ModalDialog {
        id: guide
        property int step: 0
        function start() { step = 0; open() }
        function next() {
            if (step === 0 && !fx.enabled) {
                fx.enabled = true
                if (!fx.enabled) { win.toast(qsTr("Could not start voice effects")); return }
            }
            if (step === 2) close()
            else ++step
        }
        title: [qsTr("Welcome to Koemori"), qsTr("Pick a starting point"), qsTr("Hear the difference")][step]
        anchors.centerIn: parent
        width: Math.min(win.sp(480), win.width - 48)
        closePolicy: Popup.CloseOnEscape
        onClosed: hints.guideSeen = true
        component GuideText: Label {
            Layout.fillWidth: true
            wrapMode: Text.WordWrap
            color: win.m3.surfaceVariantInk
            font.pixelSize: win.sp(14)
        }
        StackLayout {
            anchors.left: parent.left
            anchors.right: parent.right
            currentIndex: guide.step
            ColumnLayout {
                spacing: 16
                GuideText { text: qsTr("Three short steps to a cleaner voice. First: which microphone do you use?") }
                RowLayout {
                    spacing: 12
                    IconImage {
                        source: "data/icons/" + win.kindIcon(fx.deviceKind) + ".svg"
                        sourceSize: Qt.size(win.sp(28), win.sp(28))
                        color: win.m3.primary
                    }
                    Label {
                        Layout.fillWidth: true
                        text: fx.deviceLabel || qsTr("No input found")
                        font.pixelSize: win.sp(16)
                        font.weight: Font.Medium
                        wrapMode: Text.WordWrap
                    }
                }
                GuideText { text: qsTr("Plug in a headset or USB mic at any time: Koemori detects it and keeps separate settings for each microphone.") }
                Item { Layout.fillHeight: true }
            }
            ColumnLayout {
                spacing: 16
                GuideText { text: qsTr("Pick a voice preset that fits your room. You can fine-tune every effect afterwards.") }
                Flow {
                    Layout.fillWidth: true
                    spacing: 8
                    Repeater {
                        model: ["Clean Voice", "Podcast", "Gaming", "Quiet Room", "Natural"]
                        ActionButton {
                            required property string modelData
                            kind: fx.preset === modelData ? "tonal" : "outline"
                            text: fx.presetTitle(modelData)
                            tip: fx.presetHint(modelData)
                            onClicked: fx.loadPreset(modelData)
                        }
                    }
                }
                GuideText { text: qsTr("Now: %1").arg(fx.presetTitle(fx.preset)); color: win.m3.primary }
                Item { Layout.fillHeight: true }
            }
            ColumnLayout {
                spacing: 16
                GuideText { text: qsTr("Record a short test clip on the Voice page, or switch between Original and With FX to compare.") }
                Compare { Layout.fillWidth: true }
                GuideText { text: qsTr("This Original / With FX toggle stays at the bottom left of the window.") }
                Item { Layout.fillHeight: true }
            }
        }
        footer: DialogButtonBox {
            TextButton {
                text: guide.step === 0 ? qsTr("Skip") : qsTr("Back")
                tip: guide.step === 0 ? qsTr("Close the guide; it stays available on the About page") : qsTr("Previous step")
                DialogButtonBox.buttonRole: DialogButtonBox.ActionRole
                onClicked: guide.step === 0 ? guide.close() : --guide.step
            }
            ActionButton {
                text: guide.step === 0 && !fx.enabled ? qsTr("Turn on and continue") : guide.step === 2 ? qsTr("Done") : qsTr("Continue")
                tip: guide.step === 2 ? qsTr("Close the guide; it stays available on the About page") : qsTr("Next step")
                enabled: guide.step > 0 || fx.deviceLabel !== ""
                DialogButtonBox.buttonRole: DialogButtonBox.ActionRole
                onClicked: guide.next()
            }
        }
    }

    ModalDialog {
        id: renameDialog
        property string target
        readonly property string name: renameField.text.trim()
        readonly property bool taken: name !== target && fx.presets.includes(name)
        readonly property bool usable: name !== "" && !taken && !name.includes("/") && !name.startsWith(".")
        function ask(preset) { target = preset; renameField.text = preset; noteField.text = fx.presetHint(preset); open() }
        title: qsTr("Edit preset")
        anchors.centerIn: parent
        onOpened: { renameField.forceActiveFocus(); renameField.selectAll() }
        onAccepted: if ((name !== target && !fx.renamePreset(target, name)) || !fx.setPresetNote(name, noteField.text))
                        win.toast(qsTr("Could not save the preset"))
        ColumnLayout {
            spacing: 8
            TextField {
                id: renameField
                implicitWidth: win.sp(320)
                font.pixelSize: win.sp(16)
                maximumLength: 60
                placeholderText: qsTr("Preset name")
                Accessible.name: placeholderText
                onAccepted: if (renameDialog.usable) renameDialog.accept()
            }
            Label {
                text: renameDialog.taken ? qsTr("Another preset has this name.")
                    : renameDialog.name !== "" && !renameDialog.usable ? qsTr("A name can't contain \"/\" or start with a dot.") : " "
                color: win.m3.error
                font.pixelSize: win.sp(12)
            }
            TextField {
                id: noteField
                implicitWidth: win.sp(320)
                font.pixelSize: win.sp(16)
                maximumLength: 120
                placeholderText: qsTr("Description (optional)")
                Accessible.name: placeholderText
                onAccepted: if (renameDialog.usable) renameDialog.accept()
            }
            Label {
                text: noteField.length + "/120"
                color: win.m3.surfaceVariantInk
                font.pixelSize: win.sp(11)
                Layout.alignment: Qt.AlignRight
            }
        }
        footer: DialogButtonBox {
            TextButton {
                text: qsTr("Cancel")
                tip: qsTr("Close without changing anything")
                DialogButtonBox.buttonRole: DialogButtonBox.RejectRole
            }
            TextButton {
                text: qsTr("Save")
                tip: qsTr("Save the name and description")
                enabled: renameDialog.usable
                DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
            }
        }
    }

    ModalDialog {
        id: changelogDialog
        title: qsTr("What's new")
        anchors.centerIn: parent
        width: Math.min(win.sp(560), win.width - 48)
        height: Math.min(560, win.height - 48)
        standardButtons: Dialog.Close
        Component.onCompleted: win.setTip(standardButton(Dialog.Close), qsTr("Close"), qsTr("Close this window"))
        Flickable {
            anchors.fill: parent
            anchors.rightMargin: -12
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentHeight: notes.implicitHeight
            ScrollBar.vertical: ThinBar {}
            Label {
                id: notes
                width: changelogDialog.availableWidth
                text: shell.changelog().replace(/^# .*\n+/, "")
                textFormat: Text.MarkdownText
                wrapMode: Text.WordWrap
                color: win.m3.surfaceInk
                onLinkActivated: (url) => Qt.openUrlExternally(url)
            }
        }
    }

    ModalDialog {
        id: deleteDialog
        property string target
        title: qsTr("Delete this preset?")
        anchors.centerIn: parent
        ColumnLayout {
            spacing: 12
            RowLayout {
                spacing: 12
                IconImage {
                    source: "data/icons/tune.svg"
                    sourceSize: Qt.size(win.sp(22), win.sp(22))
                    color: win.m3.surfaceVariantInk
                }
                Label {
                    Layout.preferredWidth: win.sp(360)
                    text: deleteDialog.target
                    font.pixelSize: win.sp(18)
                    font.weight: Font.Medium
                    elide: Text.ElideRight
                }
            }
            Label {
                Layout.preferredWidth: win.sp(400)
                wrapMode: Text.WordWrap
                color: win.m3.surfaceVariantInk
                text: qsTr("It's removed from your presets for good. This can't be undone, but you can import or save it again.")
            }
            Label {
                visible: deleteDialog.target === fx.preset
                Layout.preferredWidth: win.sp(400)
                wrapMode: Text.WordWrap
                color: win.m3.surfaceVariantInk
                text: qsTr("It's the preset in use: the sound stays as it is until you pick another one.")
            }
        }
        footer: DialogButtonBox {
            TextButton {
                text: qsTr("Cancel")
                tip: qsTr("Close without changing anything")
                DialogButtonBox.buttonRole: DialogButtonBox.RejectRole
            }
            ActionButton {
                kind: "danger"
                text: qsTr("Delete")
                tip: qsTr("Delete this preset for good")
                icon.source: "data/icons/White_Trash.svg"
                DialogButtonBox.buttonRole: DialogButtonBox.DestructiveRole
                onClicked: { fx.deletePreset(deleteDialog.target); deleteDialog.close() }
            }
        }
    }

    FileDialog {
        id: importDialog
        title: qsTr("Import a preset file")
        nameFilters: [qsTr("Koemori presets (*.json)"), qsTr("All files (*)")]
        onAccepted: win.toast(fx.importFile(selectedFile) ? qsTr("Imported as \"%1\"").arg(fx.preset)
                                                          : qsTr("Could not read a Koemori preset from this file."))
    }

    FileDialog {
        id: exportDialog
        title: qsTr("Export preset")
        fileMode: FileDialog.SaveFile
        defaultSuffix: "json"
        nameFilters: [qsTr("Koemori preset (*.json)")]
        onAccepted: win.toast(fx.exportFile(selectedFile) ? qsTr("Preset exported") : qsTr("Could not write the file"))
    }

    FileDialog {
        id: backupDialog
        title: qsTr("Back up settings and presets")
        fileMode: FileDialog.SaveFile
        defaultSuffix: "json"
        nameFilters: [qsTr("Koemori backup (*.json)")]
        onAccepted: win.toast(fx.backup(selectedFile) ? qsTr("Backup saved") : qsTr("Could not write the file"))
    }

    FileDialog {
        id: restoreFile
        title: qsTr("Choose a backup")
        nameFilters: [qsTr("Koemori backup (*.json)")]
        onAccepted: restoreDialog.open()
    }

    ModalDialog {
        id: restoreDialog
        title: qsTr("Restore this backup?")
        anchors.centerIn: parent
        ColumnLayout {
            Label {
                Layout.preferredWidth: win.sp(400)
                wrapMode: Text.WordWrap
                color: win.m3.surfaceVariantInk
                text: qsTr("It replaces your current settings, and presets with the same name. Your other presets stay. Koemori then restarts, so microphone audio pauses for a moment.")
            }
        }
        footer: DialogButtonBox {
            TextButton {
                text: qsTr("Cancel")
                tip: qsTr("Close without changing anything")
                DialogButtonBox.buttonRole: DialogButtonBox.RejectRole
            }
            ActionButton {
                text: qsTr("Restore")
                tip: qsTr("Replace the current settings with the backup")
                DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
            }
        }
        onAccepted: {
            if (fx.restoreBackup(restoreFile.selectedFile)) shell.restartRequested()
            else win.toast(qsTr("This file isn't a Koemori backup, or it could not be restored"))
        }
    }

    // M3 snackbar.
    Popup {
        id: snack
        parent: Overlay.overlay
        x: (win.width - width) / 2
        y: win.height - height - 24
        padding: 16
        background: Rectangle { radius: 4; color: win.m3.inverseSurface }
        Label {
            id: snackLabel
            width: Math.min(implicitWidth, win.width - 80)
            wrapMode: Text.WordWrap
            color: win.m3.inverseSurfaceInk
            font.pixelSize: win.sp(14)
        }
        Timer { id: snackTimer; interval: 3000; onTriggered: snack.close() }
    }
}
