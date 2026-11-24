pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell

// The audio mixer: what is playing (MediaDeck), the default output and input with
// their devices, then every application stream, each with volume and mute. The body of the
// controls cluster's audio sheet (ControlsPopup), drawn on that sheet's GlassSurface as cards.
// Mixer holds the model.
Column {
    id: view
    // The sheet that routes Escape and Tab; controls forward their keys to it.
    property Item keyScope: null
    readonly property var forward: keyScope ? [keyScope] : []
    signal settingsRequested()
    spacing: 10
    // The colours the mixer is drawn with (the probe's surfaces() reports them).
    function colours(): var { return {text: String(output.titleColor), accent: String(output.accentColor)}; }
    // An application's icon: its desktop entry, else the icon name the stream announces.
    function appIcon(node: var): string {
        const props = node && node.properties || {};
        const name = props["application.icon-name"] || props["application.icon_name"] || "";
        const entry = DesktopEntries.heuristicLookup(props["application.process.binary"] || props["application.name"] || "");
        const icon = entry && entry.icon ? entry.icon : name;
        return icon ? Quickshell.iconPath(icon, true) : "";
    }

    // A volume slider with its mute button at the end.
    component VolumeRow: RowLayout {
        id: volumeRow
        required property var node
        required property string title
        property string symbol: "audio-volume-high"
        property string mutedSymbol: "audio-volume-muted"
        property string symbolCategory: "status"
        readonly property bool available: Mixer.available(node)
        readonly property bool muted: Mixer.muted(node)
        property alias slider: slider
        width: parent ? parent.width : 0
        spacing: Theme.gap
        ControlSlider {
            id: slider
            Keys.forwardTo: view.forward
            Layout.fillWidth: true
            enabled: volumeRow.available
            accent: volumeRow.muted ? Theme.palette.muted : Theme.toneFor(view)
            level: Math.min(100, Mixer.volume(volumeRow.node))
            context: volumeRow.node
            Accessible.name: volumeRow.title + " volume"
            onCommitted: (percent, originalContext) => Mixer.setVolume(originalContext, percent)
        }
        ControlButton {
            Keys.forwardTo: view.forward
            implicitWidth: 30; implicitHeight: 30; compact: true
            symbol: volumeRow.muted ? volumeRow.mutedSymbol : volumeRow.symbol
            category: volumeRow.muted ? "status" : volumeRow.symbolCategory
            ink: volumeRow.muted ? Theme.palette.critical : Theme.palette.text
            accent: volumeRow.muted ? Theme.palette.critical : Theme.toneFor(view)
            hint: (volumeRow.muted ? "Unmute " : "Mute ") + volumeRow.title
            enabled: volumeRow.available
            selected: volumeRow.muted
            Accessible.name: hint
            onClicked: Mixer.toggleMute(volumeRow.node)
        }
    }
    // A device that can become the default.
    component DeviceChoice: Button {
        id: choice
        required property var modelData
        readonly property bool current: Mixer.isDefault(modelData)
        Keys.forwardTo: view.forward
        width: parent ? parent.width : 0
        implicitHeight: 30
        padding: 6
        hoverEnabled: true
        focusPolicy: Qt.TabFocus
        Accessible.name: (current ? "Default: " : "Use ") + Mixer.label(modelData)
        onClicked: Mixer.setDefault(modelData)
        background: Rectangle {
            radius: Theme.controlRadius
            color: choice.current ? Theme.fade(Theme.palette.selectionFill, .16)
                : Theme.fade(Theme.palette.text, choice.down ? Theme.pressedAlpha : choice.hovered ? Theme.hoverAlpha : 0)
            border.width: choice.visualFocus ? Theme.focusWidth : 0
            border.color: Theme.palette.focus
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
        }
        contentItem: RowLayout {
            spacing: Theme.gap
            Rectangle {
                Layout.preferredWidth: 6; Layout.preferredHeight: 6; radius: 3
                Layout.alignment: Qt.AlignVCenter
                color: choice.current ? Theme.toneFor(view) : Theme.fade(Theme.palette.text, .25)
            }
            UiText {
                Layout.fillWidth: true; Layout.minimumWidth: 0
                text: Mixer.label(choice.modelData)
                elide: Text.ElideRight
                strong: choice.current
                color: choice.current ? Theme.palette.bright : Theme.palette.muted
            }
        }
    }
    // An endpoint card: header, slider, and a device chip that unfolds the device list.
    component EndpointCard: Card {
        id: endpointCard
        property var node: null
        property var devices: []
        property string levelSymbol: "audio-volume-high"
        property string mutedSymbol: "audio-volume-muted"
        property bool expanded: false
        readonly property bool muted: Mixer.muted(node)
        readonly property color titleColor: Theme.palette.bright
        readonly property color accentColor: endpointLevel.slider.accent
        width: parent ? parent.width : 0
        symbol: muted ? mutedSymbol : levelSymbol
        tone: muted ? Theme.palette.critical : Theme.palette.text
        subtitle: muted ? "Muted" : ""
        value: !Mixer.available(node) ? "n/a" : Math.round(endpointLevel.slider.pressed ? endpointLevel.slider.value : Mixer.volume(node)) + "%"
        Column {
            width: parent.width; spacing: 6
            VolumeRow { id: endpointLevel; node: endpointCard.node; title: endpointCard.title; symbol: endpointCard.levelSymbol; mutedSymbol: endpointCard.mutedSymbol }
            ControlButton {
                Keys.forwardTo: view.forward
                width: parent.width; implicitHeight: 28
                textRole: "supporting"
                text: Mixer.label(endpointCard.node) + (endpointCard.devices.length > 1 ? (endpointCard.expanded ? "  ▴" : "  ▾") : "")
                enabled: endpointCard.devices.length > 1
                hint: endpointCard.devices.length > 1 ? "Choose the " + endpointCard.title.toLowerCase() + " device" : ""
                accent: Theme.toneFor(view)
                onClicked: endpointCard.expanded = !endpointCard.expanded
                opacity: 1
                contentItem: UiText {
                    text: parent.text; role: "supporting"; elide: Text.ElideRight
                    horizontalAlignment: Text.AlignLeft; verticalAlignment: Text.AlignVCenter
                }
            }
            Column {
                width: parent.width; spacing: 2
                visible: endpointCard.expanded && endpointCard.devices.length > 1
                Repeater { model: ScriptModel { values: endpointCard.devices } DeviceChoice {} }
            }
        }
    }

    // Bumped each time the sheet opens: the deck goes back to its default player.
    property int openSerial: 0
    onOpenSerialChanged: deck.reset()
    // Streams of media players are driven from the deck; the list below has the rest.
    readonly property var otherStreams: Mixer.streams.filter(s => !Media.claimedStreams.includes(s))
    MediaDeck { id: deck; keyScope: view.keyScope }
    EndpointCard {
        id: output
        node: Mixer.defaultSink; devices: Mixer.sinks
        title: "Output"
        levelSymbol: Audio.outputIcon
    }
    EndpointCard {
        node: Mixer.defaultSource; devices: Mixer.sources
        title: "Microphone"
        levelSymbol: "microphone-sensitivity-high"
        mutedSymbol: "microphone-sensitivity-muted"
    }
    Column {
        width: parent.width
        spacing: 6
        visible: !Mixer.ready || view.otherStreams.length > 0
        UiText { leftPadding: 4; text: Media.allPlayers.length ? "Other apps" : "Apps"; role: "overline"; visible: view.otherStreams.length > 0 }
        UiText {
            leftPadding: 4
            width: parent.width
            visible: !Mixer.ready
            text: "Audio server unavailable"
            role: "supporting"; elide: Text.ElideRight
        }
        Flickable {
            id: apps
            width: parent.width
            visible: view.otherStreams.length > 0
            // At most three streams in view; the rest scroll.
            height: Math.min(contentHeight, 3 * 84)
            contentHeight: streams.implicitHeight
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: streams
                width: apps.width
                spacing: 6
                Repeater {
                    model: ScriptModel { values: view.otherStreams }
                    Card {
                        id: stream
                        required property var modelData
                        readonly property bool playback: Mixer.playback.includes(modelData)
                        readonly property string icon: view.appIcon(modelData)
                        width: streams.width
                        padding: 10
                        title: Mixer.label(modelData)
                        subtitle: Mixer.detail(modelData) !== Mixer.label(modelData) ? Mixer.detail(modelData) : ""
                        value: Mixer.available(modelData) ? Mixer.volume(modelData) + "%" : "n/a"
                        iconSource: icon
                        symbol: playback ? "audio-x-generic" : "audio-input-microphone"
                        category: playback ? "mimetypes" : "devices"
                        VolumeRow {
                            node: stream.modelData; title: stream.title
                            symbol: stream.playback ? "audio-volume-high" : "microphone-sensitivity-high"
                            mutedSymbol: stream.playback ? "audio-volume-muted" : "microphone-sensitivity-muted"
                        }
                    }
                }
            }
        }
    }
    RowLayout {
        width: parent.width; spacing: Theme.gap
        ControlButton {
            Keys.forwardTo: view.forward
            // pavucontrol stays installed as the fallback for profiles and ports (ADR-0005).
            text: "Device settings…"; Layout.fillWidth: true
            accent: Theme.toneFor(view)
            onClicked: view.settingsRequested()
        }
    }
}
