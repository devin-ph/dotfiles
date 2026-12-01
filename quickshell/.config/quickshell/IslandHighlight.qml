import QtQuick

// One island's highlight: it marks the control whose sheet is open, in that control's tone. It
// appears on that control at once, with no slide, and fades where it was as the sheet closes.
// `key` names the lit control ("" for none); `leftEdge` and `rightEdge` are its edges in the island.
Rectangle {
    id: root
    property string key: ""
    property real leftEdge: 0
    property real rightEdge: 0
    property color tone: Theme.palette.primary
    property bool down: false
    // The last lit control and its edges, kept while the highlight fades out (its tone too).
    property string lit: ""
    property real shownLeft: 0
    property real shownRight: 0
    function place(): void { if (key) { lit = key; shownLeft = leftEdge; shownRight = rightEdge; } }
    onKeyChanged: place()
    onLeftEdgeChanged: place()
    onRightEdgeChanged: place()
    Component.onCompleted: place()
    x: shownLeft
    width: Math.max(0, shownRight - shownLeft)
    height: Theme.barControlHeight
    radius: Theme.controlRadius
    color: Theme.fade(tone, Theme.selectedAlpha + (down ? .06 : 0))
    opacity: key ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
}
