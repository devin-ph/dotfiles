import QtQuick
import QtQuick.Controls

Slider {
    id: root
    property real level: 0
    property color accent: Theme.toneFor(root)
    property var context: null
    property var gestureContext: null
    property bool gestureActive: false
    property real draft: 0
    signal committed(real percent, var originalContext)
    // Live: a drag writes as it moves (volume, brightness); off for seeking.
    property bool liveCommit: true
    from: 0; to: 100; stepSize: 1
    implicitHeight: Theme.controlHeight
    hoverEnabled: true
    live: true
    // Only user movement writes. Backend notifications never write back, and every write of a
    // drag goes to the device it started on. After release the backend gets a moment to catch
    // up before the slider follows it again, so the knob never jumps back to a stale level.
    Binding { target: root; property: "value"; value: root.level; when: !root.pressed && !settle.running; restoreMode: Binding.RestoreNone }
    Timer { id: settle; interval: 700 }
    onPressedChanged: {
        if (pressed) { gestureContext = context; gestureActive = true; draft = value; }
        else if (gestureActive) {
            gestureActive = false;
            settle.restart();
            if (enabled && context === gestureContext) committed(draft, gestureContext);
        }
    }
    onContextChanged: gestureActive = false
    onEnabledChanged: if (!enabled) gestureActive = false
    onMoved: {
        if (pressed) {
            draft = value;
            if (liveCommit && enabled && gestureActive && context === gestureContext) committed(value, gestureContext);
        } else if (enabled) committed(value, context);
    }
    property int grooveHeight: 6
    background: Rectangle {
        x: root.leftPadding; y: root.topPadding + root.availableHeight / 2 - height / 2
        width: root.availableWidth; height: root.grooveHeight; radius: height / 2
        color: Theme.fade(Theme.palette.text, .10 + (root.hovered ? Theme.hoverAlpha : 0))
        Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
        Rectangle {
            width: Math.max(parent.height, root.visualPosition * parent.width); height: parent.height; radius: parent.radius
            color: root.enabled ? root.accent : Theme.palette.muted
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionPopup } }
        }
    }
    handle: Rectangle {
        x: root.leftPadding + root.visualPosition * (root.availableWidth - width)
        y: root.topPadding + root.availableHeight / 2 - height / 2
        width: 16; height: 16; radius: 8
        color: root.enabled ? Theme.palette.bright : Theme.palette.muted
        border.width: root.visualFocus ? Theme.focusWidth : 0
        border.color: Theme.palette.focus
        scale: root.pressed ? 1.15 : root.hovered ? 1.06 : 1
        Behavior on scale { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
        Rectangle {
            z: -1; anchors.centerIn: parent
            width: parent.width + 6; height: parent.height + 6; radius: width / 2
            color: Theme.fade(Theme.palette.shadow, .35)
        }
    }
    opacity: enabled ? 1 : Theme.disabledOpacity
}
