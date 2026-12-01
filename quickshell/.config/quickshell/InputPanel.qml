pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Pipewire

// The control centre's Input panel, opened from the square beside the microphone: the level with a
// live meter under it (is the microphone hearing me?), one list of where the sound can come from
// (each device or port as an entry; a Bluetooth headset's microphone switches it to its call
// profile), and the apps listening now. Device settings… (pavucontrol) for the rest.
Column {
    id: root
    property Item keyScope: null
    readonly property var forward: keyScope ? [keyScope] : []
    readonly property color sheetTone: Theme.palette.toneAudio
    readonly property var source: Mixer.defaultSource
    readonly property var choices: Mixer.choicesFor(true)
    spacing: Theme.sectionGap
    Component.onCompleted: { Mixer.watchDevices = true; Mixer.readPorts(); }
    Component.onDestruction: Mixer.watchDevices = false
    Column {
        width: parent.width; spacing: 8
        LevelSlider {
            id: microphone
            width: parent.width; height: Theme.controlHeight
            keyScope: root.keyScope
            tone: Theme.palette.toneAudio
            available: Mixer.available(root.source)
            level: Mixer.volume(root.source); muted: Mixer.muted(root.source); canMute: true; context: root.source
            symbolFor: () => microphone.muted ? "local/microphone-slash" : "local/microphone"
            Accessible.name: "Microphone · " + Mixer.reading(root.source)
            onMoved: (value, target) => Mixer.setVolume(target, Math.round(value))
            onMuteToggled: Mixer.toggleMute(root.source)
        }
        // What the microphone hears now, eased so it reads as a level rather than a flicker.
        Rectangle {
            x: 2; width: parent.width - 4; height: 4; radius: 2
            color: Theme.fade(Theme.palette.text, .10)
            PwNodePeakMonitor { id: peak; node: root.source; enabled: root.visible && !microphone.muted }
            Rectangle {
                height: parent.height; radius: parent.radius
                property real level: microphone.muted ? 0 : Math.min(1, Math.sqrt(peak.peak) * 1.2)
                width: parent.width * level
                color: Theme.palette.toneAudio
                Behavior on width { NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
            }
        }
        ChoiceList {
            visible: root.choices.length > 1
            items: root.choices
            current: (root.choices.find(c => c.current) || {key: null}).key
            forward: root.forward
            onChosen: key => Mixer.choose(root.choices.find(c => c.key === key), true)
        }
    }
    // The apps that have the microphone open now.
    Column {
        width: parent.width; spacing: 4
        visible: Mixer.listening.length > 0
        UiText { text: "Listening"; role: "overline" }
        Repeater {
            model: Mixer.listening
            delegate: Row {
                id: app
                required property var modelData
                readonly property string icon: Mixer.appIcon(modelData)
                height: 32; spacing: 10; leftPadding: 10
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 22; height: 22; radius: 7
                    color: Theme.fade(Theme.palette.toneAudio, .12)
                    Image { anchors.centerIn: parent; visible: app.icon.length > 0; width: 15; height: 15; sourceSize.width: 30; sourceSize.height: 30; source: app.icon; asynchronous: true }
                    SymbolIcon { anchors.centerIn: parent; visible: !app.icon.length; width: 13; height: 13; name: "local/microphone"; ink: Theme.palette.toneAudio }
                }
                UiText { anchors.verticalCenter: parent.verticalCenter; text: Mixer.label(app.modelData); role: "body"; strong: true }
            }
        }
    }
}
