pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

// The control centre's Output panel, opened from the square beside the volume: everything about
// the output, as on Settings' Sound page. The level, one list of where the sound can go (each
// device, or each of its ports, as an entry of its own) and every app that plays with its level (a
// tap on its icon mutes it). Devices are read again whenever they change while it shows.
Column {
    id: root
    property Item keyScope: null
    readonly property color sheetTone: Theme.palette.toneAudio
    spacing: Theme.sectionGap
    Component.onCompleted: Mixer.readPorts()
    SoundOutput { keyScope: root.keyScope }
    Column {
        width: parent.width; spacing: 8
        visible: apps.count > 0
        UiText { text: "Apps"; role: "overline" }
        ScrollView {
            id: appsScroll
            width: parent.width; height: Math.min(260, apps.implicitHeight)
            clip: true; contentWidth: availableWidth
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            SoundApps { id: apps; width: appsScroll.availableWidth; keyScope: root.keyScope }
        }
    }
}
