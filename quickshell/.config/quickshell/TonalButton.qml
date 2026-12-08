import QtQuick

// A LabelButton on a borderless soft accent wash, for the one action that stands out where it sits.
LabelButton {
    id: root
    property color tone: Theme.toneFor(root)
    ink: hovered ? Theme.palette.bright : tone
    emphasized: true
    background: Rectangle {
        radius: Theme.controlRadius
        color: Theme.fade(root.tone, root.down ? .28 : root.hovered ? .22 : Theme.selectedAlpha)
        border.width: root.visualFocus ? Theme.focusWidth : 0
        border.color: Theme.palette.focus
        Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
    }
    HoverHandler { cursorShape: Qt.PointingHandCursor }
}
