import QtQuick
import QtQuick.Controls

// A soft, calm pill switch: track washes into the accent when on, and the ceramic bead glides
// along Theme.springs.reveal.
AbstractButton {
    id: root
    checkable: true
    property color accent: Theme.toneFor(root)
    implicitWidth: 38; implicitHeight: 22
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    opacity: enabled ? 1 : Theme.disabledOpacity
    Spring { id: press; value: 1; target: 1; epsilon: .0005 }
    onPressedChanged: press.to(pressed ? .94 : 1, Theme.springs.press)
    background: Rectangle {
        radius: height / 2
        color: Theme.fade(Theme.palette.text, (Theme.isLight ? .16 : .12) + (root.hovered ? Theme.hoverAlpha : 0))
        border.width: root.visualFocus ? Theme.focusWidth : 0
        border.color: Theme.palette.focus
        Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
        Rectangle {
            anchors.fill: parent; radius: parent.radius
            opacity: root.checked ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.motionPopup; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveGlass } }
            color: root.accent
        }
    }
    contentItem: Item {
        Rectangle {
            width: root.height - 6; height: width; radius: width / 2
            y: 3
            x: knob.value
            scale: press.value
            color: root.checked ? Theme.palette.onAccent : (Theme.isLight ? Theme.palette.surface : Theme.palette.bright)
            Follow { id: knob; goal: root.checked ? root.width - root.height + 3 : 3; spec: Theme.springs.reveal }
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionPopup } }
        }
    }
}
