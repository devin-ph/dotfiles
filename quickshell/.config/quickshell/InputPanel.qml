pragma ComponentBehavior: Bound
import QtQuick

// The control centre's Input panel, opened from the square beside the microphone: everything about
// the input, as on Settings' Sound page. The level with a live meter under it, one list of where
// the sound can come from, the line while the noise filter is off, and the apps listening now.
Column {
    id: root
    property Item keyScope: null
    readonly property color sheetTone: Theme.palette.toneAudio
    spacing: Theme.sectionGap
    Component.onCompleted: Mixer.readPorts()
    Column {
        width: parent.width; spacing: 8
        SoundInput { keyScope: root.keyScope }
        NoiseFilterLine { keyScope: root.keyScope }
    }
    Column {
        width: parent.width; spacing: 8
        visible: apps.count > 0
        UiText { text: "Listening"; role: "overline" }
        SoundApps { id: apps; keyScope: root.keyScope; listening: true }
    }
}
