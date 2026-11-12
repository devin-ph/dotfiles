import QtQuick
import Quickshell

// One pin (Pins) as a floating window titled "Pin <id>": Hyprland floats it in the bottom-right corner
// and keeps it on every workspace (hypr/rules.lua), and resizes it like any window
// (Super + right drag). The capture fills it, keeping its shape. Drag it with the left button to
// move it, scroll to zoom it about the pointer, double-click to reopen it in the annotator, Escape (or closing the window) removes it.
FloatingWindow {
    id: root
    required property var modelData
    title: "Pin " + modelData.id
    color: Theme.palette.popup
    implicitWidth: modelData.w
    implicitHeight: modelData.h
    // Hyprland maps a floating window at its minimum size when that is larger than what it picks:
    // ask for the full size first, then let it be resized smaller.
    minimumSize: Qt.size(modelData.w, modelData.h)
    Timer { interval: 600; running: true; onTriggered: root.minimumSize = Qt.size(80, 60) }
    visible: true
    onVisibleChanged: if (!visible) Pins.remove(modelData.id)
    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Pins.remove(root.modelData.id)
        Image {
            anchors.fill: parent
            source: "file://" + root.modelData.path
            fillMode: Image.PreserveAspectFit
            smooth: true; mipmap: true
            cache: false
        }
        MouseArea {
            anchors.fill: parent
            property point down
            property bool moving: false
            cursorShape: Qt.OpenHandCursor
            onPressed: mouse => { down = Qt.point(mouse.x, mouse.y); moving = false; }
            // A drag (not a click) hands the move to the compositor.
            onPositionChanged: mouse => {
                if (!pressed || moving) return;
                if (Math.hypot(mouse.x - down.x, mouse.y - down.y) > 4) { moving = true; root.startSystemMove(); }
            }
            onDoubleClicked: Pins.edit(root.modelData)
            onWheel: wheel => Pins.zoom(root.modelData, Math.pow(1.12, wheel.angleDelta.y / 120),
                wheel.x / Math.max(1, width), wheel.y / Math.max(1, height))
        }
    }
}
