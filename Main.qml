import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Material
import QtQuick.Layouts
import QtCore
import Qt.labs.settings
import QtQuick.Dialogs

ApplicationWindow {
    id: w
    visible: true
    width: 980
    height: 720
    minimumWidth: 860
    minimumHeight: 560
    title: "Koemori Purevoice"
    color: material.background

    // Closing the window keeps the FX running in the tray, like suzune.
    onClosing: (close) => {
        if (shell.tray) { close.accepted = false; w.hide() }
        else Qt.quit()
    }

    // ------------------------------------------------------------ appearance
    // Settings live in QSettings via Qt.labs.settings; Shell reads them for
    // the tray icon.
    Settings {
        id: ui
        property string theme: "system"
        property string accent: "blue"
        property string visualizerStyle: "bars"
        property bool systemFont: true
        property bool tray: true
    }

    QtObject {
        id: appearance
        readonly property bool dark: w.palette.window.x < 0.5
        readonly property bool light: !dark
        readonly property color accent: {
            switch (ui.accent) {
            case "teal": return "#0d9488"
            case "green": return "#16a34a"
            case "amber": return "#d97706"
            case "rose": return "#e11d48"
            case "violet": return "#7c3aed"
            case "slate": return "#475569"
            default: return "#2563eb"
            }
        }
        readonly property color accentContainer: dark ? Qt.darker(accent, 1.9) : Qt.lighter(accent, 1.55)
        readonly property color window: dark ? "#101418" : "#f4f6f8"
        readonly property color surface: dark ? "#181c21" : "#ffffff"
        readonly property color surfaceHigh: dark ? "#20252b" : "#f0f2f5"
        readonly property color line: dark ? "#2a3038" : "#dde2e8"
        readonly property color text: dark ? "#e8ebef" : "#1a1f26"
        readonly property color text2: dark ? "#9aa4b0" : "#5d6875"
        readonly property color knob: dark ? "#c9d1da" : "#3a4450"
    }

    QtObject {
        id: material
        property color primary: appearance.accent
        property color primaryInk: "white"
        property color primaryContainer: appearance.accentContainer
        property color primaryContainerInk: appearance.dark ? "#dbeafe" : "#1e3a8a"
        property color secondaryContainer: appearance.dark ? "#232a33" : "#e6e9ee"
        property color secondaryContainerInk: appearance.text
        property color surface: appearance.surface
        property color surfaceVariant: appearance.surfaceHigh
        property color surfaceInk: appearance.text
        property color surfaceVariantInk: appearance.text2
        property color outline: appearance.line
        property color outlineVariant: appearance.line
        property color error: "#dc2626"
        property color background: appearance.window
        property int cornerRadiusSmall: 10
        property int cornerRadiusMedium: 14
        property int cornerRadiusLarge: 20
    }

    QtObject {
        id: fonts
        readonly property string ui: ui.systemFont ? "" : "Roboto"
        readonly property int base: 14
    }

    QtObject {
        id: app
        property var window: w
        property int page: 0
        property string toast: ""
        property int toastMs: 0
        property string guide: ""
        function setPage(i) { page = i }
        function toastMsg(msg, ms) { toast = msg; toastMs = ms || 1800 }
        function buzz() {}
        function openUrl(u) { Qt.openUrlExternally(u) }
    }

    // Global tooltip text, bound by every control via ToolTip attached prop.
    QtObject {
        id: tip
        property string text: ""
    }


    // The tagline, penned letter by letter; after a while the letters drift off the same way
    // and the next line is written. Every Tagline shows this one state.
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
        running: w.visible
        loops: Animation.Infinite
        ScriptAction { script: { quill.pen = 0; quill.leaving = false } }
        NumberAnimation { target: quill; property: "pen"; from: 0; to: quill.span; duration: quill.span * 38 }
        PauseAnimation { duration: 6000 }
        ScriptAction { script: { quill.pen = 0; quill.leaving = true } }
        NumberAnimation { target: quill; property: "pen"; from: 0; to: quill.span; duration: quill.span * 16 }
        ScriptAction { script: { quill.pen = 0; quill.index = (quill.index + 1) % quill.lines.length; quill.leaving = false } }
    }

    // ------------------------------------------------------------ components
    component Card: Rectangle {
        color: material.surface
        radius: material.cornerRadiusMedium
        border.color: material.outlineVariant
        border.width: 1
        implicitHeight: col.implicitHeight + 28
        implicitWidth: 280
        Column {
            id: col
            anchors.fill: parent
            anchors.margins: 14
            spacing: 8
        }
    }

    component FocusRing: Rectangle {
        anchors.fill: parent
        radius: (parent.radius || 0) + 3
        color: "transparent"
        border.color: material.primary
        border.width: 2
        opacity: 0
        visible: opacity > 0
        Behavior on opacity { NumberAnimation { duration: 120 } }
    }

    component ActionButton: Button {
        id: b
        property bool tonal: false
        property bool round: false
        implicitHeight: 36
        leftPadding: 14; rightPadding: 14
        contentItem: Text {
            text: b.text
            font.pixelSize: fonts.base
            font.weight: Font.Medium
            color: b.tone === material.error ? material.error
                 : b.down || b.checked ? material.primaryInk
                 : b.tone === material.primary ? material.primary : material.surfaceInk
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
        }
        background: Rectangle {
            radius: b.round ? width / 2 : material.cornerRadiusSmall
            color: b.down || b.checked ? material.primary
                 : b.hovered ? (b.tone === material.primary ? Qt.alpha(material.primary, 0.12)
                    : b.tone === material.error ? Qt.alpha(material.error, 0.10) : material.surfaceVariant)
                 : b.tone === material.primary || b.tone === material.error ? "transparent"
                 : b.tone === material.secondaryContainer ? material.secondaryContainer : material.surface
            border.color: !b.tone && !b.down && !b.checked ? material.outlineVariant : "transparent"
            border.width: 1
        }
        onHoveredChanged: if (hovered && app.window.activeFocusItem) {}
    }

    component TextButton: Button {
        id: b
        implicitHeight: 32
        padding: 8
        contentItem: Text {
            text: b.text
            font.pixelSize: fonts.base
            color: b.down ? material.primary : material.primary
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: material.cornerRadiusSmall
            color: b.down ? Qt.alpha(material.primary, 0.16) : b.hovered ? Qt.alpha(material.primary, 0.08) : "transparent"
        }
    }

    component IconButton: Button {
        id: b
        property string iconName: ""
        implicitWidth: 34; implicitHeight: 34
        padding: 0
        contentItem: Image {
            anchors.centerIn: parent
            width: 20; height: 20
            source: "data/icons/" + b.iconName + ".svg"
            sourceSize.width: 40; sourceSize.height: 40
            opacity: b.enabled ? 1 : 0.38
            asynchronous: true
        }
        background: Rectangle {
            radius: width / 2
            color: b.down ? Qt.alpha(material.primary, 0.18) : b.hovered && b.enabled ? material.surfaceVariant : "transparent"
        }
    }

    component SectionLabel: Text {
        color: material.surfaceVariantInk
        font.pixelSize: 12
        font.weight: Font.Medium
        font.letterSpacing: 0.6
    }

    component SettingRow: RowLayout {
        id: row
        property alias label: lbl.text
        property alias description: desc.text
        property bool last: false
        property bool danger: false
        default property alias control: holder.data
        spacing: 16
        Layout.fillWidth: true
        implicitHeight: Math.max(implicitLabelHeight, implicitControlHeight) + (row.last ? 0 : 12)
        readonly property int implicitLabelHeight: lbl.implicitHeight + (desc.visible ? desc.implicitHeight + 2 : 0)
        readonly property int implicitControlHeight: holder.childrenRect.height
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            Label {
                id: lbl
                text: row.label
                color: row.danger ? material.error : material.surfaceInk
                font.pixelSize: fonts.base
                font.weight: Font.Medium
                Layout.fillWidth: true
                wrapMode: Text.Wrap
            }
            Label {
                id: desc
                visible: text.length > 0
                text: row.description
                color: material.surfaceVariantInk
                font.pixelSize: 12
                wrapMode: Text.Wrap
                Layout.fillWidth: true
            }
        }
        Item {
            id: holder
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: childrenRect.width
            implicitHeight: childrenRect.height
        }
        Rectangle { visible: !row.last; height: 1; color: material.outlineVariant; Layout.fillWidth: false; Layout.preferredWidth: 0 }
    }

    component Segmented: Rectangle {
        id: seg
        property var model: []
        property int currentIndex: 0
        signal activated(int index)
        implicitHeight: 36
        radius: material.cornerRadiusSmall
        color: material.surfaceVariant
        border.color: material.outlineVariant
        Row {
            anchors.fill: parent
            anchors.margins: 3
            spacing: 2
            Repeater {
                model: seg.model
                Button {
                    id: cell
                    required property var modelData
                    required property int index
                    readonly property bool on: seg.currentIndex === index
                    Layout.fillWidth: true
                    implicitHeight: seg.height - 6
                    contentItem: Text {
                        text: cell.modelData
                        font.pixelSize: fonts.base
                        font.weight: cell.on ? Font.Medium : Font.Normal
                        color: cell.on ? material.primaryInk : material.surfaceVariantInk
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    background: Rectangle {
                        radius: material.cornerRadiusSmall - 2
                        color: cell.on ? material.primary : cell.hovered ? Qt.alpha(material.primary, 0.10) : "transparent"
                    }
                    onClicked: seg.activated(index)
                }
            }
        }
    }

    // Slim horizontal meter used by the level display.
    component ThinBar: Rectangle {
        id: bar
        property double value: 0
        property color barColor: material.primary
        color: material.surfaceVariant
        radius: height / 2
        implicitHeight: 8
        clip: true
        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, bar.value))
            height: parent.height
            radius: parent.radius
            color: bar.barColor
        }
    }

    // Log-frequency spectrum from spec.bars, drawn as rounded bars.
    component SpectrumView: Item {
        id: sv
        property var bars: []
        property double peak: 0
        property string style: "bars"
        implicitHeight: 56
        clip: true
        Canvas {
            id: cv
            anchors.fill: parent
            onPaint: {
                const ctx = getContext("2d")
                ctx.reset()
                const n = sv.bars.length
                if (!n) return
                const w = width / n, gap = Math.max(1, w * 0.25)
                const base = height - 2
                for (let i = 0; i < n; ++i) {
                    const v = Math.max(0, Math.min(1, sv.bars[i]))
                    const h = Math.max(2, v * (height - 4))
                    ctx.fillStyle = appearance.accent
                    if (sv.style === "line") {
                        ctx.beginPath()
                        const x = i * w + w / 2, y = base - v * (height - 4)
                        i === 0 ? ctx.moveTo(x, y) : ctx.lineTo(x, y)
                        if (i === n - 1) ctx.stroke()
                    } else {
                        ctx.beginPath()
                        ctx.roundedRect(i * w + gap / 2, base - h, w - gap, h, 2, 2)
                        ctx.fill()
                    }
                }
                if (sv.style === "line") { ctx.strokeStyle = appearance.accent; ctx.lineWidth = 2; ctx.stroke() }
                // Peak marker.
                const py = base - Math.max(0, Math.min(1, sv.peak)) * (height - 4)
                ctx.fillStyle = material.error
                ctx.fillRect(0, py - 1, width, 2)
            }
            Connections {
                target: sv
                function onBarsChanged() { cv.requestPaint() }
                function onPeakChanged() { cv.requestPaint() }
                function onStyleChanged() { cv.requestPaint() }
            }
        }
    }

    component LazyPage: Loader {
        property var pageObject: null
        anchors.fill: parent
        sourceComponent: pageObject
        active: app.window.visible && app.page === pageObject.pageIndex
    }

    component Page: FocusScope {
        id: page
        property int pageIndex: 0
        property alias header: hdr.data
        default property alias content: body.data
        focus: true
        Item {
            id: body
            anchors.fill: parent
            anchors.topMargin: hdr.height
        }
        Loader {
            id: hdr
            width: parent.width
            height: item ? item.implicitHeight : 0
        }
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
                color: material.primary
                opacity: ink
                transform: Translate { y: (quill.leaving ? -7 : 7) * (1 - ink) }
                Accessible.ignored: true
            }
        }
    }

    component NavItem: AbstractButton {
        id: nav
        property string glyph: ""
        property string label: ""
        property bool active: false
        implicitHeight: 48
        contentItem: RowLayout {
            spacing: 12
            Image {
                source: "data/icons/" + nav.glyph + ".svg"
                sourceSize.width: 22; sourceSize.height: 22
                Layout.preferredWidth: 24
                Layout.preferredHeight: 24
                fillMode: Image.PreserveAspectFit
                opacity: nav.active ? 1 : 0.7
            }
            Text {
                text: nav.label
                color: nav.active ? material.primaryContainerInk : material.surfaceVariantInk
                font.pixelSize: fonts.base
                font.weight: nav.active ? Font.Medium : Font.Normal
                Layout.fillWidth: true
            }
        }
        background: Rectangle {
            radius: height / 2
            color: nav.active ? material.primaryContainer
                 : nav.hovered ? Qt.alpha(material.surfaceInk, 0.08) : "transparent"
        }
    }

    component ModalDialog: Dialog {
        id: dlg
        property string description: ""
        modal: true
        anchors.centerIn: parent
        padding: 20
        width: Math.min(420, w.width - 48)
        background: Rectangle {
            color: material.surface
            radius: material.cornerRadiusLarge
            border.color: material.outlineVariant
        }
        header: ColumnLayout {
            spacing: 4
            Label { text: dlg.title; color: material.surfaceInk; font.pixelSize: 18; font.weight: Font.Medium }
            Label { visible: text !== ""; text: dlg.description !== undefined ? dlg.description : ""; color: material.surfaceVariantInk; font.pixelSize: 12; wrapMode: Text.Wrap }
        }
        footer: DialogButtonBox {
            standardButtons: DialogButtonBox.Ok | DialogButtonBox.Cancel
        }
    }

    // ------------------------------------------------------------ header
    Rectangle {
        id: hdr
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: 64
        color: material.surface
        border.color: material.outlineVariant
        border.width: 0
        Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 1; color: material.outlineVariant }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 24
            anchors.rightMargin: 16
            spacing: 16
            ColumnLayout {
                spacing: 0
                Label {
                    text: "Koemori Purevoice"
                    color: material.surfaceInk
                    font.pixelSize: 20
                    font.weight: Font.DemiBold
                }
                Tagline { font.pixelSize: 12 }
                Label {
                    text: fx.deviceLabel !== "" ? fx.deviceLabel : qsTr("No input detected")
                    color: material.surfaceVariantInk
                    font.pixelSize: 12
                    elide: Text.ElideRight
                    Layout.maximumWidth: 320
                }
            }
            Item { Layout.fillWidth: true }
            // Enable switch — the main control, always reachable.
            Switch {
                id: enableSw
                checked: fx.enabled
                onToggled: fx.enabled = checked
                contentItem: Text {
                    text: enableSw.checked ? qsTr("FX On") : qsTr("FX Off")
                    color: material.surfaceInk
                    font.pixelSize: fonts.base
                    leftPadding: enableSw.indicator.width + 8
                    verticalAlignment: Text.AlignVCenter
                }
                indicator: Rectangle {
                    implicitWidth: 46; implicitHeight: 26
                    radius: 13
                    color: enableSw.checked ? material.primary : material.surfaceVariant
                    border.color: enableSw.checked ? "transparent" : material.outline
                    Rectangle {
                        x: enableSw.checked ? parent.width - width - 3 : 3
                        anchors.verticalCenter: parent.verticalCenter
                        width: 20; height: 20; radius: 10
                        color: enableSw.checked ? "white" : material.surfaceVariantInk
                        Behavior on x { NumberAnimation { duration: 150 } }
                    }
                }
            }
            Rectangle {
                visible: fx.modified
                radius: 10
                color: Qt.alpha(material.primary, 0.12)
                implicitWidth: modText.implicitWidth + 16
                implicitHeight: 22
                Label {
                    id: modText
                    anchors.centerIn: parent
                    text: qsTr("Modified")
                    color: material.primary
                    font.pixelSize: 11
                    font.weight: Font.Medium
                }
            }
        }
    }

    RowLayout {
        anchors.top: hdr.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        spacing: 0

        // ---------------------------------------------------------- sidebar
        Rectangle {
            Layout.preferredWidth: 208
            Layout.fillHeight: true
            color: material.surface
            border.color: material.outlineVariant
            border.width: 0
            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: material.outlineVariant }

            ColumnLayout {
                anchors.fill: parent
                anchors.topMargin: 20
                anchors.bottomMargin: 16
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 4

                Repeater {
                    model: [
                        { "glyph": "tune", "label": qsTr("Voice") },
                        { "glyph": "star", "label": qsTr("Presets") },
                        { "glyph": "speaker", "label": qsTr("Apps") },
                        { "glyph": "settings", "label": qsTr("Settings") },
                        { "glyph": "info", "label": qsTr("About") }
                    ]
                    delegate: NavItem {
                        required property var modelData
                        required property int index
                        glyph: modelData.glyph
                        label: modelData.label
                        active: app.page === index
                        Layout.fillWidth: true
                        onClicked: app.setPage(index)
                    }
                }
                Item { Layout.fillHeight: true }
                Label {
                    text: "Koemori Purevoice " + shell.version
                    color: material.surfaceVariantInk
                    font.pixelSize: 11
                    opacity: 0.7
                }
            }
        }

        // ---------------------------------------------------------- pages
        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: app.page
            clip: true

            VoicePage {}
            PresetsPage {}
            AppsPage {}
            SettingsPage {}
            AboutPage {}
        }
    }

    // ------------------------------------------------------------ toast
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 24
        width: toastText.implicitWidth + 32
        height: 40
        radius: material.cornerRadiusSmall
        color: material.inverseSurface !== undefined ? "#32363c" : "#32363c"
        border.color: "#00000033"
        visible: app.toastMs > 0
        opacity: visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 150 } }
        Timer {
            interval: app.toastMs; running: app.toastMs > 0; repeat: false
            onTriggered: app.toastMs = 0
        }
        Text {
            id: toastText
            anchors.centerIn: parent
            text: app.toast
            color: "white"
            font.pixelSize: fonts.base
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
    property bool last: false
    spacing: 10
    Layout.fillWidth: true
    implicitHeight: 30
    onValueChanged: if (!s.pressed && Math.abs(s.value - value) > 1e-9) s.value = value
    Component.onCompleted: s.value = value
    Label {
        id: lbl
        text: p.label
        color: material.surfaceVariantInk
        font.pixelSize: 12
        Layout.preferredWidth: 110
        elide: Text.ElideRight
    }
    Slider {
        id: s
        from: p.min; to: p.max; stepSize: p.step
        Layout.fillWidth: true
        implicitHeight: 26
        padding: 0
        background: Rectangle {
            x: s.leftPadding; y: s.topPadding + s.availableHeight / 2 - 3
            width: s.availableWidth; height: 6; radius: 3
            color: material.surfaceVariant
            Rectangle {
                width: s.visualPosition * parent.width; height: parent.height; radius: 3
                color: material.primary
            }
        }
        handle: Rectangle {
            x: s.leftPadding + s.visualPosition * (s.availableWidth - width)
            y: s.topPadding + s.availableHeight / 2 - height / 2
            width: 14; height: 14; radius: 7
            color: s.pressed ? material.primary : material.surface
            border.color: material.primary
            border.width: 2
        }
        onMoved: p.edited(value)
    }
    Label {
        text: (p.step < 0.1 ? p.value.toFixed(2) : p.step < 1 ? p.value.toFixed(1) : Math.round(p.value)) + p.suffix
        color: material.surfaceInk
        font.pixelSize: 12
        Layout.preferredWidth: 64
        horizontalAlignment: Text.AlignRight
    }
}

component FxCard: Card {
    id: card
    property string title: ""
    property bool active: true
    property bool canToggle: true
    signal enableToggled(bool on)
    default property alias controls: ctl.data
    ColumnLayout {
        id: ctl
        Layout.fillWidth: true
        spacing: 6
        RowLayout {
            Layout.fillWidth: true
            Label {
                text: card.title
                color: material.surfaceInk
                font.pixelSize: 15
                font.weight: Font.Medium
                Layout.fillWidth: true
            }
            Switch {
                id: cardSw
                visible: card.canToggle
                checked: card.active
                onToggled: card.enableToggled(checked)
                indicator: Rectangle {
                    implicitWidth: 40; implicitHeight: 22
                    radius: 11
                    color: cardSw.checked ? material.primary : material.surfaceVariant
                    border.color: cardSw.checked ? "transparent" : material.outline
                    Rectangle {
                        x: cardSw.checked ? parent.width - width - 3 : 3
                        anchors.verticalCenter: parent.verticalCenter
                        width: 16; height: 16; radius: 8
                        color: cardSw.checked ? "white" : material.surfaceVariantInk
                    }
                }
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
    id: vp
    pageIndex: 0
    header: ColumnLayout {
        spacing: 2
        Label { text: qsTr("Voice"); color: material.surfaceInk; font.pixelSize: 22; font.weight: Font.Bold }
        Label {
            text: fx.backend + (fx.source !== "" ? " · " + fx.source : " · " + qsTr("automatic input"))
            color: material.surfaceVariantInk; font.pixelSize: 12
        }
    }
    Flickable {
        anchors.fill: parent
        anchors.margins: 24
        contentWidth: width
        contentHeight: col.implicitHeight
        clip: true
        flickableDirection: Flickable.VerticalFlick
        boundsBehavior: Flickable.StopAtBounds
        ColumnLayout {
            id: col
            width: vp.width - 48
            spacing: 16

            // Level + input card
            Card {
                Layout.fillWidth: true
                ColumnLayout {
                    spacing: 10
                    RowLayout {
                        Layout.fillWidth: true
                        Label { text: qsTr("Input level"); color: material.surfaceInk; font.pixelSize: 15; font.weight: Font.Medium; Layout.fillWidth: true }
                        Label {
                            text: fx.deviceLabel !== "" ? fx.deviceLabel : qsTr("No input")
                            color: material.surfaceVariantInk; font.pixelSize: 12
                            elide: Text.ElideRight; Layout.maximumWidth: 260
                        }
                    }
                    SpectrumView {
                        Layout.fillWidth: true
                        implicitHeight: 56
                        bars: spec.bars
                        peak: spec.peak
                        style: ui.visualizerStyle
                    }
                    ThinBar {
                        Layout.fillWidth: true
                        value: spec.peak
                        implicitHeight: 6
                    }
                }
            }

            // Quick hint
            Label {
                visible: fx.preset === "Natural" && !fx.modified
                text: qsTr("Pick a preset on the Presets page, or switch on an effect below.")
                color: material.surfaceVariantInk; font.pixelSize: 13; wrapMode: Text.Wrap
                Layout.fillWidth: true
            }

            // Gain — always on top, no switch (0 dB = unchanged).
            FxCard {
                id: gainCard
                Layout.fillWidth: true
                title: qsTr("Gain")
                canToggle: false
                enabled: true
                Param { label: qsTr("Level"); min: -24; max: 24; step: 0.5; suffix: " dB"; value: fx.fx.gainDb
                        onEdited: function(v) { fx.setFx("gainDb", v) } }
            }

            Flow {
                Layout.fillWidth: true
                spacing: 16
                FxCard {
                    width: (vp.width - 48 - 32) / 2
                    title: qsTr("Auto Gain")
                    active: fx.fx.agc
                    onEnableToggled: function(on) { fx.setFx("agc", on) }
                    Param { label: qsTr("Target"); min: -60; max: 0; step: 1; suffix: " dB"; value: fx.fx.agcDb
                            onEdited: function(v) { fx.setFx("agcDb", v) } }
                }
                FxCard {
                    width: (vp.width - 48 - 32) / 2
                    title: qsTr("Noise Reduction")
                    active: fx.fx.nr
                    onEnableToggled: function(on) { fx.setFx("nr", on) }
                    Param { label: qsTr("Amount"); min: 0; max: 1; step: 0.01; value: fx.fx.nrAmount
                            onEdited: function(v) { fx.setFx("nrAmount", v) } }
                }
                FxCard {
                    width: (vp.width - 48 - 32) / 2
                    title: qsTr("Noise Gate")
                    active: fx.fx.gate
                    onEnableToggled: function(on) { fx.setFx("gate", on) }
                    Param { label: qsTr("Threshold"); min: -90; max: -20; step: 1; suffix: " dB"; value: fx.fx.gateDb
                            onEdited: function(v) { fx.setFx("gateDb", v) } }
                }
                FxCard {
                    width: (vp.width - 48 - 32) / 2
                    title: qsTr("De-esser")
                    active: fx.fx.deess
                    onEnableToggled: function(on) { fx.setFx("deess", on) }
                    Param { label: qsTr("Threshold"); min: -50; max: -10; step: 1; suffix: " dB"; value: fx.fx.deessDb
                            onEdited: function(v) { fx.setFx("deessDb", v) } }
                }
                FxCard {
                    width: (vp.width - 48 - 32) / 2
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
                            onEdited: function(v) { fx.setFx("compRel", v) }; last: true }
                }
                FxCard {
                    width: (vp.width - 48 - 32) / 2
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
}

component PresetsPage: Page {
    id: pp
    pageIndex: 1
    property string editing: ""
    property string draftName: ""
    header: ColumnLayout {
        spacing: 2
        RowLayout {
            Label { text: qsTr("Presets"); color: material.surfaceInk; font.pixelSize: 22; font.weight: Font.Bold; Layout.fillWidth: true }
            TextButton { text: qsTr("Save current…"); onClicked: saveDialog.open() }
            TextButton { text: qsTr("Import"); onClicked: importDlg.open() }
            TextButton { text: qsTr("Export"); onClicked: exportDlg.open() }
        }
        Label {
            text: qsTr("%1 preset(s)").arg(fx.presets.length)
            color: material.surfaceVariantInk; font.pixelSize: 12
        }
    }
    Flickable {
        anchors.fill: parent
        anchors.margins: 24
        contentWidth: width
        contentHeight: flow.implicitHeight
        clip: true
        flickableDirection: Flickable.VerticalFlick
        boundsBehavior: Flickable.StopAtBounds
        Flow {
            id: flow
            width: pp.width - 48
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
                    width: Math.floor((flow.width - 32) / 3)
                    height: 148
                    radius: material.cornerRadiusMedium
                    color: active ? Qt.alpha(material.primary, 0.10) : material.surface
                    border.color: active ? material.primary : material.outlineVariant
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
                                color: material.surfaceInk; font.pixelSize: 15; font.weight: Font.Medium
                                elide: Text.ElideRight; Layout.fillWidth: true
                            }
                            IconButton {
                                iconName: "push_pin"
                                onClicked: fx.setPinned(pc.modelData, !pc.pinned)
                                ToolTip.visible: hovered; ToolTip.text: pc.pinned ? qsTr("Unpin") : qsTr("Pin")
                            }
                        }
                        Text {
                            text: fx.presetHint(pc.modelData)
                            color: material.surfaceVariantInk; font.pixelSize: 11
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
                            color: material.primary; font.pixelSize: 11; font.weight: Font.Medium
                            elide: Text.ElideRight; Layout.fillWidth: true
                        }
                        RowLayout {
                            spacing: 4
                            ActionButton {
                                text: pc.active ? qsTr("Active") : qsTr("Use")
                                tonal: pc.active
                                onClicked: fx.loadPreset(pc.modelData)
                            }
                            IconButton {
                                iconName: "edit";
                                visible: !pc.builtin
                                onClicked: { pp.editing = pc.modelData; pp.draftName = pc.modelData; renameDlg.open() }
                            }
                            IconButton {
                                iconName: "White_Trash";
                                visible: !pc.builtin
                                onClicked: { deleteDlg.target = modelData; deleteDlg.open() }
                            }
                        }
                    }
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton
                        onClicked: if (!pc.active) fx.loadPreset(pc.modelData)
                    }
                    TapHandler { acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchScreen }
                }
            }
        }
    }

    ModalDialog {
        id: saveDialog
        title: qsTr("Save preset")
        description: qsTr("Name for the current settings.")
        contentItem: TextField {
            id: saveName
            placeholderText: qsTr("Preset name")
            color: material.surfaceInk
            onAccepted: { fx.savePreset(saveName.text); saveDialog.close() }
        }
        onOpened: saveName.text = ""
        onAccepted: { fx.savePreset(saveName.text); app.toastMsg(qsTr("Preset saved")) }
    }
    ModalDialog {
        id: renameDlg
        title: qsTr("Rename preset")
        description: qsTr("New name for %1.").arg(pp.editing)
        contentItem: TextField {
            id: renameField
            text: pp.draftName
            color: material.surfaceInk
            onAccepted: { if (fx.renamePreset(pp.editing, renameField.text)) { app.toastMsg(qsTr("Renamed")); pp.editing = "" } }
        }
        onAccepted: { if (fx.renamePreset(pp.editing, renameField.text)) { app.toastMsg(qsTr("Renamed")); pp.editing = "" } }
    }
    ModalDialog {
        id: deleteDlg
        property string target: ""
        title: qsTr("Delete preset?")
        description: qsTr("%1 will be removed.").arg(deleteDlg.target)
        contentItem: Item {}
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
    id: ap
    pageIndex: 2
    header: ColumnLayout {
        spacing: 2
        Label { text: qsTr("Recording apps"); color: material.surfaceInk; font.pixelSize: 22; font.weight: Font.Bold }
        Label {
            text: fx.enabled ? qsTr("Apps listed here record from your mic. Bypass sends one app the raw input.")
                             : qsTr("Enable the FX to route apps through it.")
            color: material.surfaceVariantInk; font.pixelSize: 12; wrapMode: Text.Wrap; Layout.fillWidth: true
        }
    }
    ListView {
        anchors.fill: parent
        anchors.margins: 24
        clip: true
        model: apps
        spacing: 8
        boundsBehavior: Flickable.StopAtBounds
        delegate: Rectangle {
            id: row
            required property var model
            required property int index
            width: ListView.view.width
            height: 64
            radius: material.cornerRadiusMedium
            color: material.surface
            border.color: material.outlineVariant
            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12; anchors.rightMargin: 12
                spacing: 12
                Rectangle {
                    width: 40; height: 40; radius: 10
                    color: material.surfaceVariant
                    Image {
                        anchors.fill: parent
                        anchors.margins: 6
                        source: model.icon
                        visible: status === Image.Ready
                        fillMode: Image.PreserveAspectFit
                        asynchronous: true
                    }
                    Text {
                        anchors.centerIn: parent
                        visible: parent.parent.children[1].status !== Image.Ready
                        text: (model.name || "?").charAt(0).toUpperCase()
                        color: material.surfaceVariantInk; font.pixelSize: 16; font.weight: Font.Medium
                    }
                }
                ColumnLayout {
                    spacing: 0; Layout.fillWidth: true
                    Label { text: model.name; color: material.surfaceInk; font.pixelSize: 14; font.weight: Font.Medium; elide: Text.ElideRight; Layout.fillWidth: true }
                    Label { text: model.detail; color: material.surfaceVariantInk; font.pixelSize: 11; elide: Text.ElideRight; Layout.fillWidth: true }
                }
                Slider {
                    id: vol
                    from: 0; to: 150; stepSize: 1
                    value: model.muted ? 0 : Math.round(model.volume * 100)
                    Layout.preferredWidth: 110
                    onMoved: if (!model.muted) apps.setVolume(model.id, value / 100)
                    background: Rectangle { x: vol.leftPadding; y: vol.topPadding + vol.availableHeight/2 - 2; width: vol.availableWidth; height: 4; radius: 2; color: material.surfaceVariant
                        Rectangle { width: vol.visualPosition * parent.width; height: parent.height; radius: 2; color: material.primary } }
                    handle: Rectangle { x: vol.leftPadding + vol.visualPosition * (vol.availableWidth - width); y: vol.topPadding + vol.availableHeight/2 - height/2; width: 12; height: 12; radius: 6; color: material.primary }
                }
                Switch {
                    id: muteSw
                    checked: model.muted
                    onToggled: apps.setMuted(model.id, checked)
                    indicator: Rectangle { implicitWidth: 36; implicitHeight: 20; radius: 10; color: muteSw.checked ? material.error : material.surfaceVariant; border.color: muteSw.checked ? "transparent" : material.outline
                        Rectangle { x: muteSw.checked ? parent.width - width - 2 : 2; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; radius: 8; color: muteSw.checked ? "white" : material.surfaceVariantInk } }
                }
                Switch {
                    id: bypassSw
                    checked: model.bypassed
                    onToggled: apps.setBypassed(model.id, checked)
                    ToolTip.visible: hovered; ToolTip.text: qsTr("Bypass FX")
                    indicator: Rectangle { implicitWidth: 36; implicitHeight: 20; radius: 10; color: bypassSw.checked ? material.primary : material.surfaceVariant; border.color: bypassSw.checked ? "transparent" : material.outline
                        Rectangle { x: bypassSw.checked ? parent.width - width - 2 : 2; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; radius: 8; color: bypassSw.checked ? "white" : material.surfaceVariantInk } }
                    contentItem: Text { text: qsTr("FX"); color: material.surfaceVariantInk; font.pixelSize: 10; horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter }
                }
            }
        }
        Label {
            anchors.centerIn: parent
            visible: apps.ids.length === 0
            text: fx.enabled ? qsTr("No app is recording right now.") : qsTr("Enable FX to see recording apps.")
            color: material.surfaceVariantInk; font.pixelSize: 13
        }
    }
}

component SettingsPage: Page {
    id: sp
    pageIndex: 3
    header: ColumnLayout {
        spacing: 2
        Label { text: qsTr("Settings"); color: material.surfaceInk; font.pixelSize: 22; font.weight: Font.Bold }
    }
    Flickable {
        anchors.fill: parent
        anchors.margins: 24
        contentWidth: width
        contentHeight: col.implicitHeight
        clip: true
        flickableDirection: Flickable.VerticalFlick
        boundsBehavior: Flickable.StopAtBounds
        ColumnLayout {
            id: col
            width: sp.width - 48
            spacing: 16

            Card {
                Layout.fillWidth: true
                ColumnLayout {
                    spacing: 4
                    SectionLabel { text: qsTr("INPUT").toUpperCase() }
                    SettingRow {
                        label: qsTr("Microphone")
                        description: qsTr("Automatic follows the system default input.")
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
                            contentItem: Text {
                                text: srcBox.displayText; color: material.surfaceInk; font.pixelSize: fonts.base
                                verticalAlignment: Text.AlignVCenter; leftPadding: 12; rightPadding: srcBox.indicator.width + 8
                                elide: Text.ElideRight
                            }
                            background: Rectangle { radius: material.cornerRadiusSmall; color: material.surfaceVariant; border.color: material.outlineVariant
                                Rectangle { anchors.right: parent.right; anchors.rightMargin: 10; anchors.verticalCenter: parent.verticalCenter; width: 10; height: 10; color: material.surfaceVariantInk; rotation: 45; antialiasing: true } }
                            indicator: Item {}
                            displayText: srcBox.model && srcBox.model[srcBox.currentIndex] ? srcBox.model[srcBox.currentIndex].label : ""
                        }
                    }
                }
            }

            Card {
                Layout.fillWidth: true
                ColumnLayout {
                    spacing: 4
                    SectionLabel { text: qsTr("STARTUP").toUpperCase() }
                    SettingRow {
                        label: qsTr("Launch at login")
                        description: qsTr("Start Koemori in the tray when you log in.")
                        control: Switch {
                            id: autostartSw
                            checked: shell.autostart
                            onToggled: shell.autostart = checked
                            indicator: Rectangle { implicitWidth: 40; implicitHeight: 22; radius: 11; color: autostartSw.checked ? material.primary : material.surfaceVariant; border.color: autostartSw.checked ? "transparent" : material.outline
                                Rectangle { x: autostartSw.checked ? parent.width - width - 3 : 3; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; radius: 8; color: autostartSw.checked ? "white" : material.surfaceVariantInk } }
                        }
                    }
                    SettingRow {
                        label: qsTr("Tray icon")
                        description: qsTr("Show Koemori in the system tray.")
                        last: true
                        control: Switch {
                            id: traySw
                            checked: ui.tray
                            onToggled: { ui.tray = checked; shell.tray = checked }
                            indicator: Rectangle { implicitWidth: 40; implicitHeight: 22; radius: 11; color: traySw.checked ? material.primary : material.surfaceVariant; border.color: traySw.checked ? "transparent" : material.outline
                                Rectangle { x: traySw.checked ? parent.width - width - 3 : 3; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; radius: 8; color: traySw.checked ? "white" : material.surfaceVariantInk } }
                        }
                    }
                }
            }

            Card {
                Layout.fillWidth: true
                ColumnLayout {
                    spacing: 8
                    SectionLabel { text: qsTr("APPEARANCE").toUpperCase() }
                    RowLayout {
                        spacing: 16
                        Label { text: qsTr("Theme"); color: material.surfaceInk; font.pixelSize: fonts.base; Layout.preferredWidth: 110 }
                        Segmented {
                            Layout.fillWidth: true
                            model: [qsTr("System"), qsTr("Light"), qsTr("Dark")]
                            currentIndex: ["system", "light", "dark"].indexOf(ui.theme)
                            onActivated: function(i) { ui.theme = ["system", "light", "dark"][i] }
                        }
                    }
                    RowLayout {
                        spacing: 16
                        Label { text: qsTr("Accent"); color: material.surfaceInk; font.pixelSize: fonts.base; Layout.preferredWidth: 110 }
                        RowLayout {
                            spacing: 8
                            Repeater {
                                model: ["blue", "teal", "green", "amber", "rose", "violet", "slate"]
                                delegate: Rectangle {
                                    required property string modelData
                                    width: 26; height: 26; radius: 13
                                    color: modelData === "blue" ? "#2563eb" : modelData === "teal" ? "#0d9488"
                                         : modelData === "green" ? "#16a34a" : modelData === "amber" ? "#d97706"
                                         : modelData === "rose" ? "#e11d48" : modelData === "violet" ? "#7c3aed" : "#475569"
                                    border.color: ui.accent === modelData ? material.surfaceInk : "transparent"
                                    border.width: 2
                                    MouseArea { anchors.fill: parent; onClicked: ui.accent = modelData }
                                }
                            }
                        }
                        Item { Layout.fillWidth: true }
                    }
                    RowLayout {
                        spacing: 16
                        Label { text: qsTr("Visualizer"); color: material.surfaceInk; font.pixelSize: fonts.base; Layout.preferredWidth: 110 }
                        Segmented {
                            Layout.fillWidth: true
                            model: [qsTr("Bars"), qsTr("Line")]
                            currentIndex: ui.visualizerStyle === "line" ? 1 : 0
                            onActivated: function(i) { ui.visualizerStyle = i === 1 ? "line" : "bars" }
                        }
                    }
                    SettingRow {
                        label: qsTr("System font")
                        description: qsTr("Use the desktop font instead of the bundled Inter.")
                        last: true
                        control: Switch {
                            id: fontSw
                            checked: ui.systemFont
                            onToggled: ui.systemFont = checked
                            indicator: Rectangle { implicitWidth: 40; implicitHeight: 22; radius: 11; color: fontSw.checked ? material.primary : material.surfaceVariant; border.color: fontSw.checked ? "transparent" : material.outline
                                Rectangle { x: fontSw.checked ? parent.width - width - 3 : 3; anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; radius: 8; color: fontSw.checked ? "white" : material.surfaceVariantInk } }
                        }
                    }
                }
            }

            Card {
                Layout.fillWidth: true
                ColumnLayout {
                    spacing: 4
                    SectionLabel { text: qsTr("DATA").toUpperCase() }
                    SettingRow {
                        label: qsTr("Backup…")
                        description: qsTr("Save settings and presets to a JSON file.")
                        control: ActionButton { text: qsTr("Choose…"); onClicked: backupDlg.open() }
                    }
                    SettingRow {
                        label: qsTr("Restore…")
                        description: qsTr("Load a backup; Koemori restarts afterwards.")
                        last: true
                        control: ActionButton { text: qsTr("Choose…"); onClicked: restoreDlg.open() }
                    }
                }
            }
            Item { Layout.fillHeight: true }
        }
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
    id: ab
    pageIndex: 4
    header: ColumnLayout {
        spacing: 2
        Label { text: qsTr("About"); color: material.surfaceInk; font.pixelSize: 22; font.weight: Font.Bold }
    }
    Flickable {
        anchors.fill: parent
        anchors.margins: 24
        contentWidth: width
        contentHeight: col.implicitHeight
        clip: true
        flickableDirection: Flickable.VerticalFlick
        boundsBehavior: Flickable.StopAtBounds
        ColumnLayout {
            id: col
            width: ab.width - 48
            spacing: 16
            Card {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignHCenter
                Layout.maximumWidth: 560
                ColumnLayout {
                    spacing: 10
                    Image {
                        source: "data/koemori.svg"
                        sourceSize.width: 96; sourceSize.height: 96
                        Layout.alignment: Qt.AlignHCenter
                    }
                    Label {
                        Layout.alignment: Qt.AlignHCenter
                        text: "Koemori Purevoice " + shell.version
                        color: material.surfaceInk; font.pixelSize: 18; font.weight: Font.Bold
                    }
                    Label {
                        Layout.alignment: Qt.AlignHCenter
                        text: qsTr("Voice effects for the microphone — noise reduction, gate, de-esser, compression, limiting, AGC and gain. Made for quiet rooms and loud calls alike.")
                        color: material.surfaceVariantInk; font.pixelSize: 13; wrapMode: Text.Wrap
                        horizontalAlignment: Text.AlignHCenter; Layout.fillWidth: true
                    }
                    Label {
                        Layout.alignment: Qt.AlignHCenter
                        text: shell.techStack
                        color: material.surfaceVariantInk; font.pixelSize: 11
                        horizontalAlignment: Text.AlignHCenter
                    }
                }
            }
            Card {
                Layout.fillWidth: true
                Layout.alignment: Qt.AlignHCenter
                Layout.maximumWidth: 560
                ColumnLayout {
                    spacing: 6
                    SectionLabel { text: qsTr("COMMAND LINE").toUpperCase() }
                    Label {
                        text: "koemori status\nkoemori on | off\nkoemori load Podcast\nkoemori set compDb -20\nkoemori devices\nkoemori backup ~/koemori.json\nkoemori quit"
                        color: material.surfaceInk; font.family: fonts.ui !== "" ? fonts.ui : ""; font.pixelSize: 12
                        wrapMode: Text.Wrap; Layout.fillWidth: true
                    }
                    Label {
                        text: qsTr("See koemori --help for every command.")
                        color: material.surfaceVariantInk; font.pixelSize: 12
                    }
                }
            }
            Item { Layout.fillHeight: true }
        }
    }
}
}
