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
    visible: true
    title: "Koemori Purevoice"
    font.family: ui.systemFont ? Qt.font().family : "Roboto"
    font.pixelSize: sp(14)
    readonly property real textScale: Math.min(1.3, Math.max(1, (Screen.desktopAvailableWidth || 980) / 980))
    function sp(n) { return Math.round(n * textScale) }

    // ------------------------------------------------------------ appearance
    Settings {
        id: look
        category: "appearance"
        property string theme: "dark"     // dark | light | system | desktop
        property string accent: "#8BD8A8" // a colour, or "system" for the desktop's accent
        property string visualizerStyle: "bars" // bars | peaks | mirror | dots | line | wave
    }
    Settings {
        id: ui
        property bool systemFont: true
        property bool tray: true
    }
    SystemPalette { id: sysPalette; colorGroup: SystemPalette.Active }
    readonly property bool desktopColors: look.theme === "desktop"
    readonly property bool dark: desktopColors ? luminance(sysPalette.window) < 0.18
                               : look.theme === "system" ? luminance(sysPalette.window) < 0.18
                                                         : look.theme !== "light"
    readonly property color seed: look.accent === "system" ? sysPalette.highlight : look.accent
    readonly property real hue: Math.max(0, seed.hslHue)

    function tone(s, l) { return Qt.hsla(win.hue, s, l, 1) }
    function alpha(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
    function mix(a, b, t) { return Qt.rgba(a.r + (b.r - a.r) * t, a.g + (b.g - a.g) * t, a.b + (b.b - a.b) * t, 1) }
    function luminance(c) {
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
        readonly property color error: win.dark ? "#F2B8B5" : "#B3261E"
        readonly property color errorInk: win.dark ? "#601410" : "#FFFFFF"
        readonly property color outlineVariant: win.dark ? win.tone(0.07, 0.27) : win.tone(0.08, 0.78)
        readonly property color inverseSurface: win.dark ? win.tone(0.10, 0.88) : win.tone(0.07, 0.19)
        readonly property color inverseSurfaceInk: win.dark ? win.tone(0.07, 0.19) : win.tone(0.10, 0.93)
    }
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

    // The control a drag/wheel may change; others need a click first.
    property Item armed: null
    Shortcut { sequence: "Esc"; enabled: win.armed !== null; onActivated: win.armed = null }

    Material.theme: dark ? Material.Dark : Material.Light
    Material.background: m3.surface
    Material.primary: m3.primary
    Material.accent: m3.primary
    Material.foreground: m3.surfaceInk
    Material.containerStyle: Material.Outlined
    color: m3.surface

    readonly property int tipDelay: 1200
    readonly property QtObject app: QtObject {
        property string toast: ""
        property int toastMs: 0
        function toastMsg(msg, ms) { toast = msg; toastMs = ms || 1800 }
        function openUrl(u) { Qt.openUrlExternally(u) }
    }
    function toast(msg) { app.toastMsg(msg) }
    function setTip(button, text) {
        button.ToolTip.text = text
        button.ToolTip.delay = win.tipDelay
        button.ToolTip.visible = Qt.binding(() => button.hovered)
    }
    function db(v) { return (v > 0 ? "+" : "") + v.toFixed(1) }
    function num(t) { return parseFloat(String(t).replace(",", ".").replace(/[^0-9.\-]/g, "")) }
    function kindIcon(k) {
        return { Bluetooth: "bluetooth", Headphones: "headphones", Headset: "headphones", USB: "usb", HDMI: "tv", Laptop: "laptop" }[k] ?? "speaker"
    }

    // Closing the window keeps the FX running in the tray, like suzune.
    onClosing: (close) => {
        if (ui.tray) { close.accepted = false; win.hide() }
        else Qt.quit()
    }

    property alias page: pages.currentIndex
    readonly property bool visualizing: pages.currentIndex !== 4
    Binding {
        target: spectrum
        property: "active"
        value: (win.visualizing || pages.currentIndex === 0) && win.visible && win.visibility !== Window.Minimized
    }

    Shortcut { sequences: [StandardKey.Undo]; onActivated: fx.undo() }
    Shortcut { sequences: [StandardKey.Redo, "Ctrl+Shift+Z"]; onActivated: fx.redo() }
    Shortcut { sequence: "Ctrl+E"; onActivated: fx.enabled = !fx.enabled }

    // The tagline, penned letter by letter.
    QtObject {
        id: quill
        readonly property var lines: [
            qsTr("Thy voice, most finely wrought"),
            qsTr("For ears that catch each whispered word"),
            qsTr("To every microphone, a most agreeable tone"),
            qsTr("Each syllable attended with the utmost care"),
            qsTr("Hiss most subdued, silence most profound, I daresay"),
            qsTr("Come, lend thine ear to a gentler voice"),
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
            Switch {
                id: enableSw
                checked: fx.enabled
                onToggled: fx.enabled = checked
                contentItem: Text {
                    text: enableSw.checked ? qsTr("FX On") : qsTr("FX Off")
                    font.pixelSize: win.sp(14)
                    color: win.m3.surfaceInk
                    leftPadding: enableSw.indicator.width + 8
                    verticalAlignment: Text.AlignVCenter
                }
            }
            RowLayout {
                spacing: 6
                Layout.rightMargin: 12
                Layout.alignment: Qt.AlignVCenter
                IconImage {
                    source: "data/icons/star_fill.svg"
                    sourceSize: Qt.size(win.sp(16), win.sp(16))
                    color: win.m3.primary
                    Layout.alignment: Qt.AlignVCenter
                }
                Label { text: qsTr("Preset"); font.pixelSize: win.sp(14); color: win.m3.surfaceVariantInk; Layout.alignment: Qt.AlignVCenter }
                Label {
                    text: fx.preset + (fx.modified ? qsTr(" (modified)") : "")
                    font.pixelSize: win.sp(14); font.weight: Font.Medium
                    color: win.m3.surfaceInk; elide: Text.ElideRight
                    Layout.maximumWidth: win.sp(200); Layout.alignment: Qt.AlignVCenter
                }
            }
        }
    }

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
                font.pixelSize: win.sp(12); font.weight: Font.Medium
                color: win.m3.primaryInk
                wrapMode: Text.WordWrap
                verticalAlignment: Text.AlignVCenter
            }
        }
    }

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

            NavItem { text: qsTr("Voice"); tip: qsTr("Input level and microphone effects"); index: 0; iconName: "tune"; iconActive: "tune_fill" }
            NavItem { text: qsTr("Presets"); tip: qsTr("Pick, save, import and export presets"); index: 1; iconName: "star"; iconActive: "star_fill" }
            NavItem { text: qsTr("Apps"); tip: qsTr("Volume, mute and bypass for each recording app"); index: 2; iconName: "speaker"; iconActive: "speaker_fill" }
            NavItem { text: qsTr("Settings"); tip: qsTr("Input, startup and appearance"); index: 3; iconName: "settings"; iconActive: "settings_fill" }
            NavItem { text: qsTr("About"); tip: qsTr("Version, credits and technical details"); index: 4; iconName: "info"; iconActive: "info_fill" }
            Item { Layout.fillHeight: true }

            // Current input.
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
                            font.pixelSize: win.sp(14); Layout.fillWidth: true
                            wrapMode: Text.WordWrap; maximumLineCount: 3
                        }
                        Label {
                            text: fx.deviceKind + (fx.source ? qsTr(" · pinned") : qsTr(" · automatic")) + " · v" + shell.version
                            color: win.m3.surfaceVariantInk; font.pixelSize: win.sp(12)
                        }
                    }
                }
            }
            Label {
                text: "Koemori Purevoice " + shell.version
                color: win.m3.surfaceVariantInk; font.pixelSize: win.sp(11)
                Layout.leftMargin: 8; Layout.bottomMargin: 4
            }
        }

        // ---------------------------------------------------------- content
        ColumnLayout {
            id: contentCol
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.topMargin: 12
            Layout.bottomMargin: 12
            Layout.rightMargin: 16
            spacing: 12

            Rectangle {
                Layout.fillWidth: true
                visible: win.visualizing
                implicitHeight: win.sp(128)
                radius: 12
                color: win.m3.surfaceContainerLow
                SpectrumView { anchors.fill: parent; anchors.margins: 12 }
            }

            // Main pane.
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

    // M3 snackbar.
    Rectangle {
        id: snack
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 24
        width: snackLabel.implicitWidth + 32
        height: 48
        radius: 8
        color: win.m3.inverseSurface
        border.color: win.alpha(win.m3.surfaceInk, 0.2)
        visible: app.toastMs > 0
        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 150 } }
        Timer {
            interval: app.toastMs; running: app.toastMs > 0; repeat: false
            onTriggered: app.toastMs = 0
        }
        Text {
            id: snackLabel
            anchors.centerIn: parent
            text: app.toast
            color: win.m3.inverseSurfaceInk
            font.pixelSize: win.sp(14)
        }
    }

    // ---------------------------------------------------------- components

    component LazyPage: Loader {
        readonly property bool current: StackLayout.isCurrentItem
        active: false
        onCurrentChanged: if (current) active = true
        Component.onCompleted: if (current) active = true
    }

    component Tagline: Item {
        id: tag
        property font font
        font.family: "serif"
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

    component Card: Pane {
        Layout.fillWidth: true
        padding: 16
        Material.background: win.m3.surfaceContainer
        Material.elevation: 0
        Material.roundedScale: Material.MediumScale
    }

    component ModalDialog: Dialog {
        modal: true
        Material.background: win.m3.surfaceContainerHigh
        Overlay.modal: Rectangle {
            color: Qt.rgba(0, 0, 0, win.dark ? 0.6 : 0.4)
            Behavior on opacity { NumberAnimation { duration: 150 } }
        }
    }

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
        ScrollBar.vertical: ThinBar {
            parent: win.contentItem
            visible: page.visible
            x: contentCol.x + contentCol.width + (16 - width) / 2
            y: contentCol.y + pane.y
            height: pane.height
        }
        TapHandler { onTapped: win.armed = null }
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

    component ActionButton: Button {
        id: action
        property string tip
        ToolTip.visible: hovered && tip !== ""
        ToolTip.delay: win.tipDelay
        ToolTip.text: tip
        Accessible.description: tip
        property string kind: "tonal"
        readonly property color ink: kind === "tonal" ? win.m3.primaryContainerInk : kind === "danger" ? win.m3.errorInk : win.m3.primary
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
        }
    }

    component TextButton: Button {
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
                    ToolTip.visible: hovered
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

    // Output level after the FX (peak, dBFS).
    component LevelMeter: ColumnLayout {
        id: meter
        readonly property real lo: -48
        readonly property real fill: Math.max(0, Math.min(1, (spectrum.peak - lo) / -lo))
        spacing: 6
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: win.sp(10)
            radius: 5
            color: win.m3.surfaceContainerHigh
            Rectangle {
                width: parent.width * meter.fill
                height: parent.height
                radius: parent.radius
                color: meter.fill > 0.9 ? win.m3.error : win.m3.primary
                Behavior on width { NumberAnimation { duration: 60 } }
            }
        }
    }

// ================================================================ pages

// One labelled slider row inside an effect card.
component Param: RowLayout {
    id: p
    property alias label: lbl.text
    property real value: 0
    signal edited(real v)
    property real min: 0
    property real max: 1
    property real step: 0.01
    property string suffix: ""
    spacing: 10
    Layout.fillWidth: true
    implicitHeight: win.sp(30)
    onValueChanged: if (!s.pressed && Math.abs(s.value - value) > 1e-9) s.value = value
    Component.onCompleted: s.value = value
    Label {
        id: lbl
        text: p.label
        color: win.m3.surfaceVariantInk
        font.pixelSize: win.sp(13)
        Layout.preferredWidth: win.sp(110)
        elide: Text.ElideRight
    }
    Slider {
        id: s
        from: p.min; to: p.max; stepSize: p.step
        Layout.fillWidth: true
        implicitHeight: win.sp(26)
        padding: 0
        background: Rectangle {
            x: s.leftPadding; y: s.topPadding + s.availableHeight / 2 - win.sp(3)
            width: s.availableWidth; height: win.sp(6); radius: win.sp(3)
            color: win.m3.surfaceContainerHighest
            Rectangle {
                width: s.visualPosition * parent.width; height: parent.height; radius: parent.radius
                color: win.m3.primary
            }
        }
        handle: Rectangle {
            x: s.leftPadding + s.visualPosition * (s.availableWidth - width)
            y: s.topPadding + s.availableHeight / 2 - height / 2
            width: win.sp(14); height: win.sp(14); radius: win.sp(7)
            color: s.pressed ? win.m3.primary : win.m3.surface
            border.color: win.m3.primary
            border.width: 2
        }
        onMoved: p.edited(value)
    }
    Label {
        text: (p.step < 0.1 ? p.value.toFixed(2) : p.step < 1 ? p.value.toFixed(1) : Math.round(p.value)) + p.suffix
        color: win.m3.surfaceInk
        font.pixelSize: win.sp(13)
        Layout.preferredWidth: win.sp(64)
        horizontalAlignment: Text.AlignRight
    }
}

component FxCard: Card {
    id: card
    property string title: ""
    property bool active: true
    property bool canToggle: true
    signal enableToggled(bool on)
    default property alias controls: ctlCol.data
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 6
        RowLayout {
            Layout.fillWidth: true
            Label {
                text: card.title
                color: win.m3.surfaceInk
                font.pixelSize: win.sp(15)
                font.weight: Font.Medium
                Layout.fillWidth: true
            }
            Switch {
                id: cardSw
                visible: card.canToggle
                checked: card.active
                onToggled: card.enableToggled(checked)
            }
        }
        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: ctlCol.implicitHeight
            opacity: card.active || !card.canToggle ? 1 : 0.45
            Behavior on opacity { NumberAnimation { duration: 150 } }
            Column {
                id: ctlCol
                anchors.left: parent.left
                anchors.right: parent.right
                spacing: 2
            }
        }
    }
}

component VoicePage: Page {
    ColumnLayout {
        spacing: 12
        Label { text: qsTr("Voice"); font.pixelSize: win.sp(24); font.weight: Font.Bold }
        Label {
            text: fx.backend + (fx.source !== "" ? " · " + fx.source : " · " + qsTr("automatic input"))
            color: win.m3.surfaceVariantInk; font.pixelSize: win.sp(13)
        }

        Card {
            ColumnLayout {
                spacing: 10
                RowLayout {
                    Layout.fillWidth: true
                    Label { text: qsTr("Input level"); color: win.m3.surfaceInk; font.pixelSize: win.sp(15); font.weight: Font.Medium; Layout.fillWidth: true }
                    Label {
                        text: fx.deviceLabel !== "" ? fx.deviceLabel : qsTr("No input")
                        color: win.m3.surfaceVariantInk; font.pixelSize: win.sp(12)
                        elide: Text.ElideRight; Layout.maximumWidth: win.sp(260)
                    }
                }
                SpectrumView {
                    Layout.fillWidth: true
                    implicitHeight: win.sp(96)
                }
                LevelMeter { Layout.fillWidth: true }
            }
        }

        // Test take: record the processed voice, then play it back.
        Card {
            ColumnLayout {
                spacing: 10
                RowLayout {
                    Layout.fillWidth: true
                    Label { text: qsTr("Test"); color: win.m3.surfaceInk; font.pixelSize: win.sp(15); font.weight: Font.Medium; Layout.fillWidth: true }
                    Label {
                        visible: take.seconds > 0 || take.recording
                        text: take.recording ? qsTr("Recording… %1 s").arg(take.seconds.toFixed(1))
                                            : qsTr("%1 s").arg(take.seconds.toFixed(1)) + (take.playing ? qsTr(" · playing") : "")
                        color: take.recording ? win.m3.error : win.m3.surfaceVariantInk
                        font.pixelSize: win.sp(12)
                    }
                }
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: win.sp(8)
                    radius: win.sp(4)
                    color: win.m3.surfaceContainerHighest
                    Rectangle {
                        width: parent.width * take.level
                        height: parent.height
                        radius: parent.radius
                        color: take.recording ? win.m3.error : win.m3.primary
                        Behavior on width { NumberAnimation { duration: 60 } }
                    }
                }
                RowLayout {
                    spacing: 8
                    ActionButton {
                        text: take.recording ? qsTr("Stop") : qsTr("Record")
                        kind: take.recording ? "danger" : "tonal"
                        enabled: !take.playing
                        onClicked: take.record()
                    }
                    ActionButton {
                        text: qsTr("Play")
                        kind: "outline"
                        enabled: take.ready && !take.recording && !take.playing
                        onClicked: take.play()
                    }
                    ActionButton {
                        text: qsTr("Clear")
                        kind: "outline"
                        enabled: take.ready && !take.recording && !take.playing
                        onClicked: take.clear()
                    }
                    Label {
                        Layout.fillWidth: true
                        text: fx.enabled ? qsTr("Records what the FX produce.") : qsTr("FX are off: records the raw input.")
                        color: win.m3.surfaceVariantInk; font.pixelSize: win.sp(12)
                        elide: Text.ElideRight
                    }
                }
            }
        }

        Label {
            visible: fx.preset === "Natural" && !fx.modified
            text: qsTr("Pick a preset on the Presets page, or switch on an effect below.")
            color: win.m3.surfaceVariantInk; font.pixelSize: win.sp(13); wrapMode: Text.Wrap
            Layout.fillWidth: true
        }

        FxCard {
            Layout.fillWidth: true
            title: qsTr("Gain")
            canToggle: false
            Param { label: qsTr("Level"); min: -24; max: 24; step: 0.5; suffix: " dB"; value: fx.fx.gainDb
                    onEdited: function(v) { fx.setFx("gainDb", v) } }
        }

        Flow {
            Layout.fillWidth: true
            spacing: 16
            FxCard {
                width: (parent.width - 32) / 2
                title: qsTr("Auto Gain")
                active: fx.fx.agc
                onEnableToggled: function(on) { fx.setFx("agc", on) }
                Param { label: qsTr("Target"); min: -60; max: 0; step: 1; suffix: " dB"; value: fx.fx.agcDb
                        onEdited: function(v) { fx.setFx("agcDb", v) } }
            }
            FxCard {
                width: (parent.width - 32) / 2
                title: qsTr("Noise Reduction")
                active: fx.fx.nr
                onEnableToggled: function(on) { fx.setFx("nr", on) }
                Param { label: qsTr("Amount"); min: 0; max: 1; step: 0.01; value: fx.fx.nrAmount
                        onEdited: function(v) { fx.setFx("nrAmount", v) } }
            }
            FxCard {
                width: (parent.width - 32) / 2
                title: qsTr("Noise Gate")
                active: fx.fx.gate
                onEnableToggled: function(on) { fx.setFx("gate", on) }
                Param { label: qsTr("Threshold"); min: -90; max: -20; step: 1; suffix: " dB"; value: fx.fx.gateDb
                        onEdited: function(v) { fx.setFx("gateDb", v) } }
            }
            FxCard {
                width: (parent.width - 32) / 2
                title: qsTr("De-esser")
                active: fx.fx.deess
                onEnableToggled: function(on) { fx.setFx("deess", on) }
                Param { label: qsTr("Threshold"); min: -50; max: -10; step: 1; suffix: " dB"; value: fx.fx.deessDb
                        onEdited: function(v) { fx.setFx("deessDb", v) } }
            }
            FxCard {
                width: (parent.width - 32) / 2
                title: qsTr("Compressor")
                active: fx.fx.comp
                onEnableToggled: function(on) { fx.setFx("comp", on) }
                Param { label: qsTr("Threshold"); min: -60; max: 0; step: 1; suffix: " dB"; value: fx.fx.compDb
                        onEdited: function(v) { fx.setFx("compDb", v) } }
                Param { label: qsTr("Ratio"); min: 1; max: 10; step: 0.1; suffix: ":1"; value: fx.fx.compRatio
                        onEdited: function(v) { fx.setFx("compRatio", v) } }
                Param { label: qsTr("Attack"); min: 1; max: 200; step: 1; suffix: " ms"; value: fx.fx.compAtk
                        onEdited: function(v) { fx.setFx("compAtk", v) } }
                Param { label: qsTr("Release"); min: 20; max: 1000; step: 10; suffix: " ms"; value: fx.fx.compRel
                        onEdited: function(v) { fx.setFx("compRel", v) } }
            }
            FxCard {
                width: (parent.width - 32) / 2
                title: qsTr("Limiter")
                active: fx.fx.limiter
                onEnableToggled: function(on) { fx.setFx("limiter", on) }
                Param { label: qsTr("Ceiling"); min: -12; max: 0; step: 0.5; suffix: " dB"; value: fx.fx.limiterDb
                        onEdited: function(v) { fx.setFx("limiterDb", v) } }
            }
        }
        Item { Layout.fillHeight: true }
    }
}

component PresetsPage: Page {
    property string editing: ""
    property string draftName: ""
    ColumnLayout {
        spacing: 12
        RowLayout {
            Layout.fillWidth: true
            Label { text: qsTr("Presets"); font.pixelSize: win.sp(24); font.weight: Font.Bold; Layout.fillWidth: true }
            Label {
                text: qsTr("%1 preset(s)").arg(fx.presets.length)
                color: win.m3.surfaceVariantInk; font.pixelSize: win.sp(13)
                Layout.alignment: Qt.AlignVCenter
            }
            TextButton { text: qsTr("Save current…"); onClicked: saveDialog.open() }
            TextButton { text: qsTr("Import"); onClicked: importDlg.open() }
            TextButton { text: qsTr("Export"); onClicked: exportDlg.open() }
        }
        Flow {
            Layout.fillWidth: true
            spacing: 16
            Repeater {
                model: fx.presets
                delegate: Rectangle {
                    id: pc
                    required property string modelData
                    required property int index
                    readonly property bool builtin: fx.isBuiltin(modelData)
                    readonly property bool active: fx.preset === modelData
                    readonly property bool pinned: fx.pinned.indexOf(modelData) >= 0
                    width: Math.floor((parent.width - 32) / 3)
                    height: win.sp(148)
                    radius: 16
                    color: active ? Qt.alpha(win.m3.primary, 0.10) : win.m3.surfaceContainer
                    border.color: active ? win.m3.primary : win.m3.outlineVariant
                    border.width: active ? 2 : 1
                    ColumnLayout {
                        anchors.fill: parent
                        anchors.margins: 14
                        spacing: 6
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text {
                                text: (pc.pinned ? "📌 " : "") + pc.modelData
                                color: win.m3.surfaceInk; font.pixelSize: win.sp(15); font.weight: Font.Medium
                                elide: Text.ElideRight; Layout.fillWidth: true
                            }
                            IconButton {
                                icon.source: "data/icons/push_pin.svg"
                                icon.color: win.m3.surfaceVariantInk
                                tip: pc.pinned ? qsTr("Unpin") : qsTr("Pin")
                                onClicked: fx.setPinned(pc.modelData, !pc.pinned)
                            }
                        }
                        Text {
                            text: fx.presetHint(pc.modelData)
                            color: win.m3.surfaceVariantInk; font.pixelSize: win.sp(11)
                            wrapMode: Text.Wrap; Layout.fillWidth: true
                            maximumLineCount: 2; elide: Text.ElideRight
                            Layout.fillHeight: true
                        }
                        Text {
                            visible: fx.presetFx(pc.modelData) && Object.keys(fx.presetFx(pc.modelData)).length > 0
                            text: {
                                const m = fx.presetFx(pc.modelData); const on = []
                                if (m.nr) on.push(qsTr("NR")); if (m.gate) on.push(qsTr("Gate"))
                                if (m.deess) on.push(qsTr("De-ess")); if (m.comp) on.push(qsTr("Comp"))
                                if (m.limiter) on.push(qsTr("Limit")); if (m.agc) on.push(qsTr("AGC"))
                                if (m.gainDb !== 0) on.push(qsTr("Gain %1 dB").arg(m.gainDb))
                                return on.join(" · ")
                            }
                            color: win.m3.primary; font.pixelSize: win.sp(11); font.weight: Font.Medium
                            elide: Text.ElideRight; Layout.fillWidth: true
                        }
                        RowLayout {
                            spacing: 4
                            ActionButton {
                                text: pc.active ? qsTr("Active") : qsTr("Use")
                                kind: pc.active ? "tonal" : "outline"
                                onClicked: fx.loadPreset(pc.modelData)
                            }
                            IconButton {
                                visible: !pc.builtin
                                icon.source: "data/icons/edit.svg"
                                icon.color: win.m3.surfaceVariantInk
                                tip: qsTr("Rename")
                                onClicked: { editing = pc.modelData; draftName = pc.modelData; renameDlg.open() }
                            }
                            IconButton {
                                visible: !pc.builtin
                                icon.source: "data/icons/White_Trash.svg"
                                icon.color: win.m3.error
                                tip: qsTr("Delete")
                                onClicked: { deleteDlg.target = modelData; deleteDlg.open() }
                            }
                        }
                    }
                    TapHandler { onTapped: if (!pc.active) fx.loadPreset(pc.modelData) }
                }
            }
        }
        Item { Layout.fillHeight: true }
    }

    ModalDialog {
        id: saveDialog
        title: qsTr("Save preset")
        anchors.centerIn: parent
        width: win.sp(420)
        standardButtons: Dialog.Save | Dialog.Cancel
        TextField {
            id: saveName
            implicitWidth: win.sp(320)
            placeholderText: qsTr("Preset name")
            onAccepted: if (text.trim() !== "") saveDialog.accept()
        }
        onOpened: { saveName.text = ""; saveName.forceActiveFocus() }
        onAccepted: { fx.savePreset(saveName.text); app.toastMsg(qsTr("Preset saved")) }
    }
    ModalDialog {
        id: renameDlg
        title: qsTr("Rename preset")
        anchors.centerIn: parent
        width: win.sp(420)
        standardButtons: Dialog.Save | Dialog.Cancel
        ColumnLayout {
            Label {
                Layout.preferredWidth: win.sp(380)
                wrapMode: Text.WordWrap
                color: win.m3.surfaceVariantInk
                text: qsTr("New name for %1.").arg(editing)
            }
            TextField {
                id: renameField
                text: draftName
                implicitWidth: win.sp(320)
                onAccepted: if (text.trim() !== "") renameDlg.accept()
            }
        }
        onAccepted: { if (fx.renamePreset(editing, renameField.text)) { app.toastMsg(qsTr("Renamed")); editing = "" } }
    }
    ModalDialog {
        id: deleteDlg
        property string target: ""
        title: qsTr("Delete preset?")
        anchors.centerIn: parent
        width: win.sp(420)
        standardButtons: Dialog.Ok | Dialog.Cancel
        Label {
            Layout.preferredWidth: win.sp(380)
            wrapMode: Text.WordWrap
            color: win.m3.surfaceVariantInk
            text: qsTr("%1 will be removed.").arg(deleteDlg.target)
        }
        onAccepted: fx.deletePreset(deleteDlg.target)
    }
    FileDialog {
        id: importDlg
        fileMode: FileDialog.OpenFile
        nameFilters: [qsTr("Koemori preset (*.json)")]
        onAccepted: fx.importFile(selectedFile)
    }
    FileDialog {
        id: exportDlg
        fileMode: FileDialog.SaveFile
        nameFilters: [qsTr("Koemori preset (*.json)")]
        onAccepted: fx.exportFile(selectedFile)
    }
}

component AppsPage: Page {
    ColumnLayout {
        spacing: 12
        Label { text: qsTr("Recording apps"); font.pixelSize: win.sp(24); font.weight: Font.Bold }
        Label {
            text: fx.enabled ? qsTr("Apps listed here record from your mic. Bypass sends one app the raw input.")
                             : qsTr("Enable the FX to route apps through it.")
            color: win.m3.surfaceVariantInk; font.pixelSize: win.sp(13); wrapMode: Text.Wrap
            Layout.fillWidth: true
        }
        Column {
            Layout.fillWidth: true
            spacing: 8
            Repeater {
            model: apps
            delegate: Rectangle {
                id: row
                required property string key
                required property string name
                required property string detail
                required property string icon
                required property double volume
                required property bool muted
                required property bool bypassed
                width: parent.width
                height: win.sp(64)
                radius: 16
                color: win.m3.surfaceContainer
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12; anchors.rightMargin: 12
                    spacing: 12
                    Rectangle {
                        width: win.sp(40); height: win.sp(40); radius: win.sp(10)
                        color: win.m3.surfaceContainerHigh
                        Image {
                            id: appIcon
                            anchors.fill: parent
                            anchors.margins: 6
                            source: icon || ""
                            visible: status === Image.Ready && source.toString() !== ""
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                        }
                        Text {
                            anchors.centerIn: parent
                            visible: appIcon.status !== Image.Ready
                            text: (name || "?").charAt(0).toUpperCase()
                            color: win.m3.surfaceVariantInk; font.pixelSize: win.sp(16); font.weight: Font.Medium
                        }
                    }
                    ColumnLayout {
                        spacing: 0; Layout.fillWidth: true
                        Label { text: name; color: win.m3.surfaceInk; font.pixelSize: win.sp(14); font.weight: Font.Medium; elide: Text.ElideRight; Layout.fillWidth: true }
                        Label { text: detail; color: win.m3.surfaceVariantInk; font.pixelSize: win.sp(11); elide: Text.ElideRight; Layout.fillWidth: true }
                    }
                    Slider {
                        id: vol
                        from: 0; to: 150; stepSize: 1
                        value: muted ? 0 : Math.round(volume * 100)
                        Layout.preferredWidth: win.sp(110)
                        onMoved: if (!muted) apps.setVolume(key, value / 100)
                        background: Rectangle { x: vol.leftPadding; y: vol.topPadding + vol.availableHeight/2 - win.sp(2); width: vol.availableWidth; height: win.sp(4); radius: win.sp(2); color: win.m3.surfaceContainerHighest
                            Rectangle { width: vol.visualPosition * parent.width; height: parent.height; radius: parent.radius; color: win.m3.primary } }
                        handle: Rectangle { x: vol.leftPadding + vol.visualPosition * (vol.availableWidth - width); y: vol.topPadding + vol.availableHeight/2 - height/2; width: win.sp(12); height: win.sp(12); radius: win.sp(6); color: win.m3.primary }
                    }
                    Switch {
                        id: muteSw
                        checked: muted
                        onToggled: apps.setMuted(key, checked)
                        contentItem: Text { text: qsTr("Mute"); color: win.m3.surfaceInk; font.pixelSize: win.sp(12); leftPadding: muteSw.indicator.width + 8; verticalAlignment: Text.AlignVCenter }
                    }
                    Switch {
                        id: bypassSw
                        checked: bypassed
                        onToggled: apps.setBypassed(key, checked)
                        ToolTip.visible: hovered; ToolTip.text: qsTr("Bypass FX")
                        contentItem: Text { text: qsTr("FX"); color: win.m3.surfaceInk; font.pixelSize: win.sp(12); leftPadding: bypassSw.indicator.width + 8; verticalAlignment: Text.AlignVCenter }
                    }
                }
            }
            }
            Label {
                visible: apps.ids.length === 0
                text: fx.enabled ? qsTr("No app is recording right now.") : qsTr("Enable FX to see recording apps.")
                color: win.m3.surfaceVariantInk; font.pixelSize: win.sp(13)
                Layout.alignment: Qt.AlignHCenter
            }
        }
    }
}

component SettingsPage: Page {
    ColumnLayout {
        spacing: 12
        Label { text: qsTr("Settings"); font.pixelSize: win.sp(24); font.weight: Font.Bold }

        Card {
            Layout.fillWidth: true
            ColumnLayout {
                spacing: 4
                SectionLabel { text: qsTr("INPUT") }
                SettingRow {
                    title: qsTr("Microphone")
                    subtitle: qsTr("Automatic follows the system default input.")
                    control: ComboBox {
                        id: srcBox
                        model: [{ "key": "", "label": qsTr("Automatic") }].concat(
                            fx.devices.map(function(d) { return { "key": d.source, "label": d.label }; }))
                        currentIndex: {
                            const want = fx.source
                            for (let i = 0; i < count; ++i) if (model[i].key === want) return i
                            return 0
                        }
                        onActivated: function(i) { fx.source = model[i].key }
                        textRole: "label"
                        displayText: srcBox.model && srcBox.model[srcBox.currentIndex] ? srcBox.model[srcBox.currentIndex].label : ""
                        implicitWidth: win.sp(240)
                    }
                }
            }
        }

        Card {
            Layout.fillWidth: true
            ColumnLayout {
                spacing: 4
                SectionLabel { text: qsTr("STARTUP") }
                SettingRow {
                    title: qsTr("Launch at login")
                    subtitle: qsTr("Start Koemori in the tray when you log in.")
                    control: Switch {
                        checked: shell.autostart
                        onToggled: shell.autostart = checked
                    }
                }
                SettingRow {
                    title: qsTr("Tray icon")
                    subtitle: qsTr("Show Koemori in the system tray.")
                    control: Switch {
                        checked: ui.tray
                        onToggled: { ui.tray = checked; shell.tray = checked }
                    }
                }
            }
        }

        Card {
            Layout.fillWidth: true
            ColumnLayout {
                spacing: 8
                SectionLabel { text: qsTr("APPEARANCE") }
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 16
                    rowSpacing: 8
                    Label { text: qsTr("Theme"); color: win.m3.surfaceInk; font.pixelSize: win.sp(14); Layout.columnSpan: 2 }
                    Segmented {
                        Layout.columnSpan: 2
                        fill: true
                        options: [qsTr("Dark"), qsTr("Light"), qsTr("System"), qsTr("Desktop")]
                        current: ["dark", "light", "system", "desktop"].indexOf(look.theme)
                        onPicked: function(i) { look.theme = ["dark", "light", "system", "desktop"][i] }
                    }
                    Label { text: qsTr("Accent"); color: win.m3.surfaceInk; font.pixelSize: win.sp(14); Layout.columnSpan: 2 }
                    RowLayout {
                        Layout.columnSpan: 2
                        spacing: 10
                        Repeater {
                            model: ["#8BD8A8", "#A8C7FA", "#FFD8E4", "#C2E7FF", "#EADDFF", "#F6C177", "#FFE0B2", "#D0BCFF"]
                            delegate: Rectangle {
                                required property string modelData
                                width: win.sp(28); height: win.sp(28); radius: win.sp(14)
                                color: modelData
                                border.color: look.accent === modelData ? win.m3.surfaceInk : "transparent"
                                border.width: 2
                                MouseArea { anchors.fill: parent; onClicked: look.accent = modelData }
                            }
                        }
                        Rectangle {
                            width: win.sp(28); height: win.sp(28); radius: win.sp(14)
                            color: sysPalette.highlight
                            border.color: look.accent === "system" ? win.m3.surfaceInk : "transparent"
                            border.width: 2
                            HoverHandler { id: accentHover }
                            ToolTip.visible: accentHover.hovered; ToolTip.text: qsTr("Desktop accent")
                            MouseArea { anchors.fill: parent; onClicked: look.accent = "system" }
                        }
                        Item { Layout.fillWidth: true }
                    }
                    Label { text: qsTr("Visualizer"); color: win.m3.surfaceInk; font.pixelSize: win.sp(14); Layout.columnSpan: 2 }
                    Segmented {
                        Layout.columnSpan: 2
                        fill: true
                        options: [qsTr("Bars"), qsTr("Peaks"), qsTr("Mirror"), qsTr("Dots"), qsTr("Line"), qsTr("Wave")]
                        current: ["bars", "peaks", "mirror", "dots", "line", "wave"].indexOf(look.visualizerStyle)
                        onPicked: function(i) { look.visualizerStyle = ["bars", "peaks", "mirror", "dots", "line", "wave"][i] }
                    }
                    Label { text: qsTr("System font"); color: win.m3.surfaceInk; font.pixelSize: win.sp(14) }
                    Switch {
                        Layout.alignment: Qt.AlignRight
                        checked: ui.systemFont
                        onToggled: ui.systemFont = checked
                    }
                    Label { text: qsTr("Font size"); color: win.m3.surfaceVariantInk; font.pixelSize: win.sp(12); Layout.columnSpan: 2 }
                }
            }
        }

        Card {
            Layout.fillWidth: true
            ColumnLayout {
                spacing: 4
                SectionLabel { text: qsTr("DATA") }
                SettingRow {
                    title: qsTr("Backup…")
                    subtitle: qsTr("Save settings and presets to a JSON file.")
                    control: ActionButton { text: qsTr("Choose…"); kind: "outline"; onClicked: backupDlg.open() }
                }
                SettingRow {
                    title: qsTr("Restore…")
                    subtitle: qsTr("Load a backup; Koemori restarts afterwards.")
                    control: ActionButton { text: qsTr("Choose…"); kind: "outline"; onClicked: restoreDlg.open() }
                }
            }
        }
        Item { Layout.fillHeight: true }
    }
    FileDialog {
        id: backupDlg
        fileMode: FileDialog.SaveFile
        nameFilters: [qsTr("Koemori backup (*.json)")]
        onAccepted: { fx.backup(selectedFile); app.toastMsg(qsTr("Backup saved")) }
    }
    FileDialog {
        id: restoreDlg
        fileMode: FileDialog.OpenFile
        nameFilters: [qsTr("Koemori backup (*.json)")]
        onAccepted: { if (fx.restoreBackup(selectedFile)) { app.toastMsg(qsTr("Restored — restarting")); Qt.quit() } }
    }
}

component AboutPage: Page {
    ColumnLayout {
        spacing: 12
        Label { text: qsTr("About"); font.pixelSize: win.sp(24); font.weight: Font.Bold }
        Card {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: win.sp(560)
            ColumnLayout {
                spacing: 10
                Image {
                    source: "data/koemori.svg"
                    sourceSize.width: win.sp(96); sourceSize.height: win.sp(96)
                    Layout.alignment: Qt.AlignHCenter
                }
                Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: "Koemori Purevoice " + shell.version
                    color: win.m3.surfaceInk; font.pixelSize: win.sp(18); font.weight: Font.Bold
                }
                Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: qsTr("Voice effects for the microphone — noise reduction, gate, de-esser, compression, limiting, AGC and gain. Made for quiet rooms and loud calls alike.")
                    color: win.m3.surfaceVariantInk; font.pixelSize: win.sp(13); wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter; Layout.fillWidth: true
                }
                Label {
                    Layout.alignment: Qt.AlignHCenter
                    text: shell.techStack
                    color: win.m3.surfaceVariantInk; font.pixelSize: win.sp(11)
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }
        Card {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignHCenter
            Layout.maximumWidth: win.sp(560)
            ColumnLayout {
                spacing: 6
                SectionLabel { text: qsTr("COMMAND LINE") }
                Label {
                    text: "koemori status\nkoemori on | off\nkoemori config set <key> <value>\nkoemori presets | devices\nkoemori load|save|delete|rename|note|pin|unpin <preset>\nkoemori import|export|backup|restore <file>\nkoemori undo | redo | quit"
                    color: win.m3.surfaceVariantInk; font.pixelSize: win.sp(12); wrapMode: Text.Wrap
                    font.family: "monospace"; Layout.fillWidth: true
                }
            }
        }
        Item { Layout.fillHeight: true }
    }
}
}
