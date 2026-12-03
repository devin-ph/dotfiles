pragma ComponentBehavior: Bound
import QtQuick

// Settings' Sound page: everything about sound, in three parts.
// - Output: the level and where the sound goes (every device, or each of its ports).
// - Input: the microphone's level with a live meter, where it comes from, and a line while the
//   noise filter is off.
// - Apps: each app playing, with its level, and each app listening.
// The control centre's Output and Input panels hold the same parts for their side.
Column {
    id: root
    property Item keyScope: null
    readonly property color sheetTone: Theme.palette.toneAudio
    spacing: 28
    Component.onCompleted: Mixer.readPorts()

    Column {
        width: parent.width; spacing: 10
        UiText { text: "Output"; role: "overline" }
        SoundOutput { keyScope: root.keyScope }
    }

    Column {
        width: parent.width; spacing: 10
        UiText { text: "Input"; role: "overline" }
        SoundInput { keyScope: root.keyScope; metering: Settings.onScreen }
        NoiseFilterLine { keyScope: root.keyScope }
    }

    Column {
        width: parent.width; spacing: 10
        visible: playing.count > 0 || listening.count > 0
        UiText { text: "Apps"; role: "overline" }
        SoundApps { id: playing; keyScope: root.keyScope }
        SoundApps { id: listening; keyScope: root.keyScope; listening: true }
    }
}
