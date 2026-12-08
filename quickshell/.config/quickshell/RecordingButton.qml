import QtQuick
import QtQuick.Controls

// The bar's recording control (GLOSSARY: Recording): a red dot and the time since the recording
// started, at the start of the control cluster while a recording runs. A click stops it.
Button {
    id: root
    implicitWidth: content.implicitWidth + 16
    implicitHeight: Theme.barControlHeight
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    Accessible.name: "Recording · " + Recorder.elapsedText + " · stop"
    Spring { id: press; value: 1; target: 1; epsilon: .0005 }
    scale: press.value
    onPressedChanged: press.to(pressed ? .975 : 1, Theme.springs.press)
    // A recording is on: a calm critical wash with neutral hover and press feedback.
    background: Rectangle {
        radius: Theme.controlRadius
        color: Theme.fade(Theme.palette.critical, .14)
        border.width: root.visualFocus ? Theme.focusWidth : 0
        border.color: Theme.palette.focus
        Rectangle {
            anchors.fill: parent; radius: parent.radius
            color: Theme.fade(Theme.palette.text, root.down ? Theme.pressedAlpha : root.hovered ? Theme.hoverAlpha : 0)
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
        }
    }
    contentItem: Item {
        Row {
            id: content
            anchors.centerIn: parent
            spacing: 6
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 7; height: 7; radius: 3.5
                color: Theme.palette.critical
                SequentialAnimation on opacity {
                    running: root.visible
                    loops: Animation.Infinite
                    NumberAnimation { to: .35; duration: 900; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 1; duration: 900; easing.type: Easing.InOutSine }
                }
            }
            UiText {
                anchors.verticalCenter: parent.verticalCenter
                text: Recorder.elapsedText
                numeric: true
                color: Theme.palette.bright
            }
        }
    }
    Hint { owner: root; requested: root.hovered; text: "Stop recording" }
    onClicked: Recorder.stop()
}
