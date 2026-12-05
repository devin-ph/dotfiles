import QtQuick

// A LabelButton on a fill of its tone, for the one action that stands out where it sits
// (Disconnect). The fill deepens and the label brightens under the pointer, deeper still pressed.
LabelButton {
    id: root
    property color tone: Theme.toneFor(root)
    ink: hovered ? Theme.palette.bright : tone
    emphasized: true
    background: Rectangle {
        radius: Theme.controlRadius
        color: Theme.fade(root.tone, root.down ? .44 : root.hovered ? .34 : .2)
        border.width: root.visualFocus ? Theme.focusWidth : 0
        border.color: Theme.palette.focus
        Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
    }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
}
