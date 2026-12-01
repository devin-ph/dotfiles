pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import Quickshell

// The control centre's Output panel, opened from the square beside the volume: the level, one list
// of where the sound can go (each device, or each of its ports, as an entry of its own), and every
// app that plays with its own level (a tap on its icon mutes it). Balance and card profiles are left
// to Device settings… (pavucontrol). Devices are read again whenever they change while it shows.
Column {
    id: root
    property Item keyScope: null
    readonly property var forward: keyScope ? [keyScope] : []
    readonly property color sheetTone: Theme.palette.toneAudio
    readonly property var sink: Mixer.defaultSink
    readonly property var choices: Mixer.choicesFor(false)
    readonly property var apps: Mixer.playback.filter(n => Mixer.available(n))
    spacing: Theme.sectionGap
    Component.onCompleted: { Mixer.watchDevices = true; Mixer.readPorts(); }
    Component.onDestruction: Mixer.watchDevices = false
    function levelIcon(value: real, muted: bool): string {
        return muted ? "local/speaker-slash" : value <= 0 ? "local/speaker-none" : value < 50 ? "local/speaker-low" : "local/speaker-high";
    }
    Column {
        width: parent.width; spacing: 8
        LevelSlider {
            id: output
            width: parent.width; height: Theme.controlHeight
            keyScope: root.keyScope
            tone: Theme.palette.toneAudio
            available: Mixer.available(root.sink)
            level: Mixer.volume(root.sink); muted: Mixer.muted(root.sink); canMute: true; context: root.sink
            symbolFor: value => root.levelIcon(value, output.muted)
            Accessible.name: "Volume · " + Mixer.reading(root.sink)
            onMoved: (value, target) => Mixer.setVolume(target, Math.round(value))
            onMuteToggled: Mixer.toggleMute(root.sink)
        }
        ChoiceList {
            visible: root.choices.length > 1
            items: root.choices
            current: (root.choices.find(c => c.current) || {key: null}).key
            forward: root.forward
            onChosen: key => Mixer.choose(root.choices.find(c => c.key === key), false)
        }
    }
    Column {
        width: parent.width; spacing: 8
        visible: root.apps.length > 0
        UiText { text: "Apps"; role: "overline" }
        ScrollView {
            id: appsScroll
            width: parent.width; height: Math.min(260, appList.implicitHeight)
            visible: root.apps.length > 0
            clip: true; contentWidth: availableWidth
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            Column {
                id: appList
                width: appsScroll.availableWidth; spacing: 8
                Repeater {
                    model: root.apps
                    delegate: LevelSlider {
                        id: app
                        required property var modelData
                        readonly property string icon: Mixer.appIcon(modelData)
                        readonly property string name: Mixer.label(modelData)
                        // A media player's stream: its track, and whether it plays.
                        readonly property var player: Media.playerFor(modelData)
                        // What it plays, unless that only repeats the app's name or says nothing
                        // ("Playback", "Audio stream").
                        readonly property string playing: player && player.trackTitle ? Media.clean(player.trackTitle)
                            : Mixer.detail(modelData) !== name && !/^(playback|audio ?stream|playback stream|output)$/i.test(Mixer.detail(modelData)) ? Mixer.detail(modelData) : ""
                        width: appList.width; height: 44
                        keyScope: root.keyScope
                        tone: Theme.palette.toneAudio
                        level: Mixer.volume(modelData); muted: Mixer.muted(modelData); canMute: true; context: modelData
                        Accessible.name: name + " · " + Mixer.reading(modelData)
                        onMoved: (value, target) => Mixer.setVolume(target, Math.round(value))
                        onMuteToggled: Mixer.toggleMute(modelData)
                        leading: Component {
                            Row {
                                id: lead
                                property color ink
                                spacing: 10
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: 26; height: 26; radius: 8
                                    color: Theme.fade(lead.ink, .12)
                                    Image {
                                        anchors.centerIn: parent
                                        visible: !app.muted && app.icon.length > 0
                                        width: 18; height: 18
                                        sourceSize.width: 36; sourceSize.height: 36
                                        source: app.icon; asynchronous: true
                                    }
                                    SymbolIcon {
                                        anchors.centerIn: parent
                                        visible: app.muted || !app.icon.length
                                        width: 15; height: 15
                                        name: app.muted ? "local/speaker-slash" : "local/music-note"; ink: lead.ink
                                    }
                                }
                                Column {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: lead.width - 36
                                    spacing: 0
                                    UiText { width: parent.width; text: app.name; role: "body"; strong: true; color: lead.ink; elide: Text.ElideRight }
                                    UiText {
                                        width: parent.width
                                        visible: text.length > 0
                                        text: app.playing; role: "supporting"; elide: Text.ElideRight
                                        color: Theme.fade(lead.ink, .72)
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
