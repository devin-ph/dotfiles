import QtQuick
import QtQuick.Controls

// A pill switch: the track fills with the solid accent when on and the knob slides across.
AbstractButton {
    id: root
    checkable: true
    property color accent: Theme.toneFor(root)
    implicitWidth: 38; implicitHeight: 22
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    opacity: enabled ? 1 : Theme.disabledOpacity
    background: Rectangle {
        radius: height / 2
        color: Theme.fade(Theme.palette.text, .12 + (root.hovered ? Theme.hoverAlpha : 0))
        border.width: root.visualFocus ? Theme.focusWidth : 0
        border.color: Theme.palette.focus
        Rectangle {
            anchors.fill: parent; radius: parent.radius
            opacity: root.checked ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.motionPopup; easing.type: Easing.OutCubic } }
            color: root.accent
        }
    }
    contentItem: Item {
        Rectangle {
            width: root.height - 6; height: width; radius: width / 2
            y: 3
            x: root.checked ? root.width - width - 3 : 3
            color: root.checked ? Theme.palette.onAccent : Theme.palette.bright
            Behavior on x { NumberAnimation { duration: Theme.motionIsland; easing.type: Easing.OutQuint } }
            Behavior on color { ColorAnimation { duration: Theme.motionPopup } }
        }
    }
}
