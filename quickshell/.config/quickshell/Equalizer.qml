import QtQuick

// Three bouncing bars: the now-playing mark, shared by the bar's now-playing button and the
// media deck so both read as one thing. Still bars while paused.
Row {
    id: root
    property bool playing: false
    property color color: Theme.palette.toneAudio
    property int barWidth: 3
    property real scaleFactor: 1
    height: Theme.barIconSize * scaleFactor; spacing: 2
    Repeater {
        model: [{low: 4, high: 13, up: 380, down: 420}, {low: 6, high: 15, up: 300, down: 520}, {low: 3, high: 11, up: 450, down: 340}]
        delegate: Rectangle {
            id: bar
            required property var modelData
            required property int index
            anchors.bottom: parent.bottom
            width: root.barWidth; radius: root.barWidth / 2
            height: modelData.low * root.scaleFactor
            color: root.color
            SequentialAnimation on height {
                running: root.playing && root.visible
                loops: Animation.Infinite
                PauseAnimation { duration: bar.index * 90 }
                NumberAnimation { to: bar.modelData.high * root.scaleFactor; duration: bar.modelData.up; easing.type: Easing.InOutSine }
                NumberAnimation { to: bar.modelData.low * root.scaleFactor; duration: bar.modelData.down; easing.type: Easing.InOutSine }
                onRunningChanged: if (!running) bar.height = Qt.binding(() => bar.modelData.low * root.scaleFactor)
            }
            Behavior on height { enabled: !root.playing; NumberAnimation { duration: Theme.motionPopup } }
        }
    }
}
