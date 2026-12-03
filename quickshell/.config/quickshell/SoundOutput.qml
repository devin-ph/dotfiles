pragma ComponentBehavior: Bound
import QtQuick

// The output's level and where the sound goes (each device, or each of its ports, as an entry
// of its own): the top of the control centre's Output panel and of Settings' Sound page.
Column {
    id: root
    property Item keyScope: null
    readonly property var sink: Mixer.output
    readonly property var choices: Mixer.choicesFor(false)
    width: parent ? parent.width : 0
    spacing: 8
    LevelSlider {
        id: output
        width: parent.width; height: Theme.controlHeight
        keyScope: root.keyScope
        tone: Theme.palette.toneAudio
        available: Mixer.available(root.sink)
        level: Mixer.volume(root.sink); muted: Mixer.muted(root.sink); canMute: true; context: root.sink
        symbolFor: value => Mixer.speakerIcon(value, output.muted)
        Accessible.name: "Volume · " + Mixer.reading(root.sink)
        onMoved: (value, target) => Mixer.setVolume(target, Math.round(value))
        onMuteToggled: Mixer.toggleMute(root.sink)
    }
    ChoiceList {
        visible: root.choices.length > 0
        items: root.choices
        tone: Theme.palette.toneAudio
        current: (root.choices.find(c => c.current) || {key: null}).key
        forward: root.keyScope ? [root.keyScope] : []
        onChosen: key => Mixer.choose(root.choices.find(c => c.key === key), false)
    }
}
