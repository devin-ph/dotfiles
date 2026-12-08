import QtQuick
import QtQuick.Controls
import QtQuick.Effects

// A slim pill-track slider with a refined tactile dewdrop-tip bead settling along Theme.springs.glide.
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
    // up before the slider follows it again, so the bead never jumps back to a stale level.
    Binding { target: root; property: "value"; value: root.level; when: !root.pressed && !settle.running; restoreMode: Binding.RestoreNone }
    Timer { id: settle; interval: 700 }
    Spring { id: smoothPos; value: root.visualPosition; target: root.visualPosition; epsilon: .0005 }
    property bool seeded: false
    Component.onCompleted: { smoothPos.jump(root.visualPosition); seeded = true; }
    onVisualPositionChanged: {
        if (!seeded || root.pressed) smoothPos.jump(root.visualPosition);
        else smoothPos.to(root.visualPosition, Theme.springs.glide);
    }
    readonly property real shownPos: root.pressed ? root.visualPosition : smoothPos.value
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
            width: Math.max(parent.height, root.shownPos * parent.width); height: parent.height; radius: parent.radius
            color: root.enabled ? root.accent : Theme.palette.muted
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionPopup } }
        }
    }
    handle: Item {
        id: dewdropHandle
        x: root.leftPadding + root.shownPos * (root.availableWidth - width)
        y: root.topPadding + root.availableHeight / 2 - height / 2
        width: 14; height: 18
        Spring { id: beadScale; value: 1; target: 1; epsilon: .0005 }
        scale: beadScale.value
        Connections {
            target: root
            function onPressedChanged(): void { beadScale.to(root.pressed ? 1.12 : root.hovered ? 1.05 : 1, Theme.springs.press); }
            function onHoveredChanged(): void { if (!root.pressed) beadScale.to(root.hovered ? 1.05 : 1, Theme.springs.press); }
        }
        RectangularShadow {
            anchors.fill: bead
            radius: bead.radius
            offset.y: 2
            blur: 10
            spread: -1
            color: Theme.palette.shadow
        }
        Rectangle {
            id: bead
            anchors.fill: parent
            radius: width / 2
            color: root.enabled ? (Theme.isLight ? Theme.palette.surface : Theme.palette.bright) : Theme.palette.muted
            border.width: root.visualFocus ? Theme.focusWidth : 1
            border.color: root.visualFocus ? Theme.palette.focus : Theme.fade(root.accent, .42)
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
        }
    }
    opacity: enabled ? 1 : Theme.disabledOpacity
}
