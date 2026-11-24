pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell

// The audio mixer: what is playing (MediaDeck), then one level row per sound: the default output
// and input on one card, each over its device, then every other application stream over its app.
// The body of the controls cluster's audio sheet (ControlsPopup), drawn on that sheet's
// GlassSurface as cards. Mixer holds the model.
Column {
    id: view
    // The sheet that routes Escape and Tab; controls forward their keys to it.
    property Item keyScope: null
    readonly property var forward: keyScope ? [keyScope] : []
    signal settingsRequested()
    spacing: 10
    // An application's icon: its desktop entry, else the icon name the stream announces.
    function appIcon(node: var): string {
        const props = node && node.properties || {};
        const name = props["application.icon-name"] || props["application.icon_name"] || "";
        const entry = DesktopEntries.heuristicLookup(props["application.process.binary"] || props["application.name"] || "");
        const icon = entry && entry.icon ? entry.icon : name;
        return icon ? Quickshell.iconPath(icon, true) : "";
    }

    // A level, as the deck's app volume: the mute button, the slider and the figure (grey while
    // muted). What it belongs to (a device, an app) goes under it, in line with the slider.
    component LevelRow: Column {
        id: row
        required property var node
        // Names it in hints and accessible names ("output", "Firefox").
        required property string title
        property string symbol: "audio-volume-high"
        property string mutedSymbol: "audio-volume-muted"
        default property alias below: under.data
        readonly property bool available: Mixer.available(node)
        readonly property bool muted: Mixer.muted(node)
        width: parent ? parent.width : 0
        spacing: 0
        RowLayout {
            width: parent.width; spacing: Theme.gap
            ControlButton {
                Keys.forwardTo: view.forward
                implicitWidth: 30; implicitHeight: 30; compact: true
                symbol: row.muted ? row.mutedSymbol : row.symbol
                ink: row.muted ? Theme.palette.muted : Theme.palette.text
                accent: Theme.toneFor(view)
                hint: (row.muted ? "Unmute " : "Mute ") + row.title
                enabled: row.available
                Accessible.name: hint
                onClicked: Mixer.toggleMute(row.node)
            }
            ControlSlider {
                id: slider
                Keys.forwardTo: view.forward
                Layout.fillWidth: true; implicitHeight: 26
                enabled: row.available
                accent: row.muted ? Theme.palette.muted : Theme.toneFor(view)
                level: Math.min(100, Mixer.volume(row.node))
                context: row.node
                Accessible.name: row.title + " volume"
                onCommitted: (percent, originalContext) => Mixer.setVolume(originalContext, percent)
            }
            UiText {
                Layout.preferredWidth: 38; horizontalAlignment: Text.AlignRight
                role: "label"; numeric: true
                color: row.available && !row.muted ? Theme.palette.bright : Theme.palette.muted
                text: row.available ? Math.round(slider.pressed ? slider.value : Mixer.volume(row.node)) + "%" : "—"
            }
        }
        Column {
            id: under
            // From the slider's start; a chip's own padding (6) sits left of its text.
            x: 30 + Theme.gap - 6
            width: parent.width - x - 38 - Theme.gap
            spacing: 2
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
    // The default output or input over its device: a chip that unfolds the other devices.
    component EndpointRow: LevelRow {
        id: endpoint
        property var devices: []
        property bool expanded: false
        ControlButton {
            id: chip
            readonly property bool choosable: endpoint.devices.length > 1
            Keys.forwardTo: view.forward
            width: parent.width; implicitHeight: 24
            text: Mixer.label(endpoint.node)
            enabled: choosable
            accent: Theme.toneFor(view)
            Accessible.name: endpoint.title + " device · " + text
            onClicked: endpoint.expanded = !endpoint.expanded
            opacity: 1
            contentItem: RowLayout {
                spacing: 6
                UiText {
                    Layout.fillWidth: true; Layout.minimumWidth: 0
                    text: chip.text; role: "supporting"; elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                }
                SymbolIcon {
                    Layout.preferredWidth: 12; Layout.preferredHeight: 12
                    visible: chip.choosable
                    name: endpoint.expanded ? "go-up" : "go-down"
                    ink: Theme.palette.muted
                }
            }
        }
        Column {
            width: parent.width; spacing: 2
            visible: endpoint.expanded && endpoint.devices.length > 1
            Repeater { model: ScriptModel { values: endpoint.devices } DeviceChoice {} }
        }
    }

    // The media deck, kept by the sheet (ControlsPopup) and shown here while this view lives.
    property Item deck: null
    // Streams of media players are driven from the deck; the list below has the rest.
    readonly property var otherStreams: Mixer.streams.filter(s => !Media.claimedStreams.includes(s))
    Item {
        id: deckSlot
        width: parent.width
        implicitHeight: view.deck ? view.deck.implicitHeight : 0
        visible: !!view.deck && view.deck.players.length > 0
        property Item home: null
        Component.onCompleted: if (view.deck) { home = view.deck.parent; view.deck.parent = deckSlot; }
        Component.onDestruction: if (view.deck && view.deck.parent === deckSlot) view.deck.parent = home;
    }
    Card {
        width: parent.width
        padding: 10
        Column {
            width: parent.width; spacing: 8
            EndpointRow {
                node: Mixer.defaultSink; devices: Mixer.sinks
                title: "output"
                symbol: Mixer.outputIcon
            }
            EndpointRow {
                node: Mixer.defaultSource; devices: Mixer.sources
                title: "microphone"
                symbol: "microphone-sensitivity-high"
                mutedSymbol: "microphone-sensitivity-muted"
            }
        }
    }
    UiText {
        leftPadding: 4
        width: parent.width
        visible: !Mixer.ready
        text: "Audio server unavailable"
        role: "supporting"; elide: Text.ElideRight
    }
    Card {
        width: parent.width
        padding: 10
        visible: view.otherStreams.length > 0
        Flickable {
            id: apps
            width: parent.width
            // At most three streams in view; the rest scroll.
            height: Math.min(contentHeight, 3 * 52 + 2 * 8)
            contentHeight: streams.implicitHeight
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: streams
                width: apps.width
                spacing: 8
                Repeater {
                    model: ScriptModel { values: view.otherStreams }
                    LevelRow {
                        id: stream
                        required property var modelData
                        readonly property bool playback: Mixer.playback.includes(modelData)
                        readonly property string icon: view.appIcon(modelData)
                        readonly property string media: Mixer.detail(modelData)
                        node: modelData
                        title: Mixer.label(modelData)
                        symbol: playback ? "audio-volume-high" : "microphone-sensitivity-high"
                        mutedSymbol: playback ? "audio-volume-muted" : "microphone-sensitivity-muted"
                        RowLayout {
                            width: parent.width; height: 24; spacing: 6
                            Image {
                                id: appImage
                                Layout.leftMargin: 6
                                Layout.preferredWidth: 14; Layout.preferredHeight: 14
                                sourceSize.width: 28; sourceSize.height: 28
                                source: stream.icon; asynchronous: true
                                visible: stream.icon.length > 0 && status === Image.Ready
                            }
                            UiText {
                                Layout.fillWidth: true; Layout.minimumWidth: 0
                                Layout.leftMargin: appImage.visible ? 0 : 6
                                role: "supporting"; elide: Text.ElideRight
                                text: stream.title + (stream.media && stream.media !== stream.title ? " · " + stream.media : "")
                            }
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
