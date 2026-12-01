pragma ComponentBehavior: Bound
import QtQuick

// The now-playing mark on the bar: the live spectrum of what plays (AudioSpectrum), one rounded
// bar per band, low frequencies on the left. Each bar eases to its level, so the motion stays
// fluid at any frame rate; at rest the bars sit low and still.
Row {
    id: root
    property color color: Theme.palette.toneAudio
    property int barWidth: 3
    readonly property int floor: 3
    height: Theme.barIconSize; spacing: 2
    // Asks for the spectrum while it is on screen; each screen's bar counts once.
    property bool asking: false
    function ask(on: bool): void {
        if (on === asking) return;
        asking = on;
        AudioSpectrum.askers = Math.max(0, AudioSpectrum.askers + (on ? 1 : -1));
    }
    onVisibleChanged: ask(visible)
    Component.onCompleted: ask(visible)
    Component.onDestruction: ask(false)
    Repeater {
        model: AudioSpectrum.levels.length
        delegate: Rectangle {
            required property int index
            anchors.bottom: parent.bottom
            width: root.barWidth; radius: root.barWidth / 2
            height: root.floor + (root.height - root.floor) * (AudioSpectrum.levels[index] || 0)
            color: root.color
            Behavior on height { NumberAnimation { duration: 70; easing.type: Easing.OutQuad } }
        }
    }
}
