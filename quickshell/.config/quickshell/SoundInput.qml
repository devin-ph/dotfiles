pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Services.Pipewire

// The microphone's level with a live meter under it (is the microphone hearing me?) and where
// the sound comes from (each device or port as an entry; a Bluetooth headset's microphone
// switches it to its call profile): the top of the control centre's Input panel and of Settings'
// Sound page. The microphone is the real one, also while the noise filter is the default input
// (Mixer.microphone); muting mutes it and the filter together.
Column {
    id: root
    property Item keyScope: null
    // Whether the meter may listen (Settings' window on screen).
    property bool metering: true
    readonly property var source: Mixer.microphone
    readonly property var choices: Mixer.choicesFor(true)
    width: parent ? parent.width : 0
    spacing: 8
    LevelSlider {
        id: microphone
        width: parent.width; height: Theme.controlHeight
        keyScope: root.keyScope
        tone: Theme.palette.toneAudio
        available: Mixer.available(root.source)
        level: Mixer.volume(root.source); muted: Mixer.micMuted; canMute: true; context: root.source
        symbolFor: () => microphone.muted ? "local/microphone-slash" : "local/microphone"
        Accessible.name: "Microphone · " + (Mixer.micMuted ? "Muted" : Mixer.reading(root.source))
        onMoved: (value, target) => Mixer.setVolume(target, Math.round(value))
        onMuteToggled: Mixer.toggleMicMute()
    }
    // What the microphone hears now, eased so it reads as a level rather than a flicker.
    Rectangle {
        x: 2; width: parent.width - 4; height: 4; radius: 2
        color: Theme.fade(Theme.palette.text, .10)
        PwNodePeakMonitor { id: peak; node: root.source; enabled: root.visible && root.metering && !microphone.muted }
        Rectangle {
            height: parent.height; radius: parent.radius
            property real level: microphone.muted ? 0 : Math.min(1, Math.sqrt(peak.peak) * 1.2)
            width: parent.width * level
            color: Theme.palette.toneAudio
            Behavior on width { NumberAnimation { duration: 90; easing.type: Easing.OutQuad } }
        }
    }
    ChoiceList {
        visible: root.choices.length > 0
        items: root.choices
        tone: Theme.palette.toneAudio
        current: (root.choices.find(c => c.current) || {key: null}).key
        forward: root.keyScope ? [root.keyScope] : []
        onChosen: key => Mixer.choose(root.choices.find(c => c.key === key), true)
    }
}
