import QtQuick

// A thin bar (the media sheet's position and its player's volume): a 6 px track that grows to 10 px
// under the pointer, the fill in the tone, no knob. A press jumps to the point and a drag follows it;
// with `live` off the value is written only once the drag ends (seeking), and the bar keeps showing
// where it was let go until the player has caught up.
Item {
    id: root
    property real value: 0
    property real to: 1
    property bool live: true
    property bool muted: false
    property color tone: Theme.toneFor(root)
    property Item keyScope: null
    property real stepSize: 5
    property real dragValue: 0
    readonly property bool held: pointer.pressed || settle.running
    // What the bar shows: the drag while it runs, else the value.
    readonly property real shown: held ? dragValue : value
    readonly property real position: to > 0 ? Math.max(0, Math.min(1, shown / to)) : 0
    signal moved(real value)
    implicitHeight: 16
    activeFocusOnTab: true
    Keys.forwardTo: keyScope ? [keyScope] : []
    Keys.onPressed: event => {
        const d = event.key === Qt.Key_Right || event.key === Qt.Key_Up ? 1 : event.key === Qt.Key_Left || event.key === Qt.Key_Down ? -1 : 0;
        if (!d) { event.accepted = false; return; }
        root.moved(Math.max(0, Math.min(root.to, root.value + d * root.stepSize)));
        event.accepted = true;
    }
    Accessible.role: Accessible.Slider
    Timer { id: settle; interval: 900 }
    Rectangle {
        id: track
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: pointer.containsMouse || pointer.pressed || root.activeFocus ? 10 : 6
        radius: height / 2
        color: Theme.fade(Theme.palette.text, .10)
        Behavior on height { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
        Rectangle {
            visible: root.position > 0
            height: parent.height; radius: parent.radius
            width: Math.max(parent.height, parent.width * root.position)
            color: root.muted ? Theme.fade(Theme.palette.muted, .4) : root.tone
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
        }
    }
    MouseArea {
        id: pointer
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        cursorShape: Qt.PointingHandCursor
        function at(x: real): real { return Math.max(0, Math.min(1, x / Math.max(1, width))) * root.to; }
        onPressed: mouse => { settle.stop(); root.dragValue = at(mouse.x); if (root.live) root.moved(root.dragValue); }
        onPositionChanged: mouse => { if (!pressed) return; root.dragValue = at(mouse.x); if (root.live) root.moved(root.dragValue); }
        onReleased: { settle.restart(); root.moved(root.dragValue); }
    }
}
