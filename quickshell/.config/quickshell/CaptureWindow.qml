pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland

// The capture overlay (GLOSSARY: Capture overlay): the frozen frame of the screen, full screen in
// layer q0-capture (no blur: the frame is opaque) with exclusive keyboard focus for Escape. Region
// mode dims everything but the rectangle being dragged and shows its size; window mode outlines
// the window under the pointer and names it. The toolbar at the bottom picks the mode, takes the
// whole screen or cancels.
PanelWindow {
    id: root
    screen: Capture.screen || Quickshell.screens[0] || null
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "black"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "q0-capture"
    WlrLayershell.keyboardFocus: Capture.selecting ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    visible: Capture.selecting
    property point pointer: Qt.point(-1, -1)
    property bool dragging: false
    property point anchor: Qt.point(0, 0)
    readonly property rect selection: Qt.rect(Math.min(anchor.x, pointer.x), Math.min(anchor.y, pointer.y),
        Math.abs(pointer.x - anchor.x), Math.abs(pointer.y - anchor.y))
    readonly property var hovered: Capture.mode === "window" && !toolbarHover.hovered ? Capture.windowAt(pointer.x, pointer.y) : null
    // The lit rectangle: the drag, the hovered window, or nothing (all dimmed).
    readonly property rect lit: Capture.mode === "region" ? (dragging ? selection : Qt.rect(0, 0, 0, 0))
        : hovered ? Qt.rect(hovered.x, hovered.y, hovered.w, hovered.h) : Qt.rect(0, 0, 0, 0)
    onVisibleChanged: { dragging = false; if (visible) keys.forceActiveFocus(); }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Capture.cancel()
        Image {
            anchors.fill: parent
            source: Capture.frame ? "file://" + Capture.frame : ""
            cache: false
            asynchronous: false
            smooth: false
        }
        // The dim around the lit rectangle.
        Repeater {
            model: [
                Qt.rect(0, 0, root.width, root.lit.y),
                Qt.rect(0, root.lit.y + root.lit.height, root.width, root.height - root.lit.y - root.lit.height),
                Qt.rect(0, root.lit.y, root.lit.x, root.lit.height),
                Qt.rect(root.lit.x + root.lit.width, root.lit.y, root.width - root.lit.x - root.lit.width, root.lit.height)
            ]
            delegate: Rectangle {
                required property rect modelData
                x: modelData.x; y: modelData.y; width: Math.max(0, modelData.width); height: Math.max(0, modelData.height)
                color: Qt.rgba(0, 0, 0, .42)
            }
        }
        Rectangle {
            visible: root.lit.width > 0
            x: root.lit.x - 1; y: root.lit.y - 1; width: root.lit.width + 2; height: root.lit.height + 2
            color: Capture.mode === "window" ? Theme.fade(Theme.palette.primary, .08) : "transparent"
            border.width: 2
            border.color: Theme.palette.primary
            radius: Capture.mode === "window" ? 4 : 0
        }
        // Region size, or the hovered window's app and title.
        GlassSurface {
            id: label
            visible: root.lit.width > 0
            material: "control"
            shadow: true
            width: labelRow.implicitWidth + 16; height: 26
            x: Math.max(6, Math.min(root.width - width - 6, Capture.mode === "window" ? root.lit.x + 8 : root.lit.x))
            y: Capture.mode === "window" ? Math.max(6, root.lit.y + 8)
                : root.lit.y > height + 10 ? root.lit.y - height - 6 : Math.min(root.height - height - 6, root.lit.y + root.lit.height + 6)
            Row {
                id: labelRow
                anchors.centerIn: parent
                spacing: 6
                Image {
                    visible: Capture.mode === "window" && status === Image.Ready
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16; height: 16; sourceSize: Qt.size(32, 32)
                    source: {
                        if (!root.hovered) return "";
                        const entry = DesktopEntries.heuristicLookup(root.hovered.appClass);
                        return Quickshell.iconPath(entry ? entry.icon : root.hovered.appClass.toLowerCase(), true);
                    }
                }
                UiText {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, 420); elide: Text.ElideRight
                    role: Capture.mode === "window" ? "label" : "body"
                    numeric: Capture.mode === "region"
                    text: Capture.mode === "window" ? (root.hovered ? root.hovered.title : "")
                        : Math.round(root.lit.width * Capture.scale) + " × " + Math.round(root.lit.height * Capture.scale)
                }
            }
        }
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Capture.mode === "region" ? Qt.CrossCursor : Qt.PointingHandCursor
            onPositionChanged: mouse => root.pointer = Qt.point(mouse.x, mouse.y)
            onPressed: mouse => {
                root.pointer = Qt.point(mouse.x, mouse.y);
                if (Capture.mode === "region") { root.anchor = root.pointer; root.dragging = true; }
            }
            onReleased: mouse => {
                root.pointer = Qt.point(mouse.x, mouse.y);
                if (Capture.mode === "region" && root.dragging) {
                    root.dragging = false;
                    const r = root.selection;
                    // A click is not a region: only a drag of a few pixels takes one.
                    if (r.width >= 4 && r.height >= 4) Capture.takeRegion(r.x, r.y, r.width, r.height);
                } else if (Capture.mode === "window" && root.hovered) Capture.takeWindow(root.hovered);
            }
            onExited: if (!root.dragging) root.pointer = Qt.point(-1, -1)
        }
        // The toolbar: mode, whole screen, cancel.
        GlassSurface {
            id: toolbar
            material: "sheet"
            shadow: true
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 36
            width: tools.implicitWidth + 12; height: tools.implicitHeight + 12
            opacity: root.dragging ? .25 : 1
            Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
            HoverHandler { id: toolbarHover }
            Row {
                id: tools
                anchors.centerIn: parent
                spacing: 4
                LabelButton {
                    symbol: "local/selection"; text: "Region"
                    selected: Capture.mode === "region"
                    onClicked: Capture.mode = "region"
                }
                LabelButton {
                    symbol: "local/app-window"; text: "Window"
                    selected: Capture.mode === "window"
                    onClicked: Capture.mode = "window"
                }
                Rectangle { width: 1; height: 20; anchors.verticalCenter: parent.verticalCenter; color: Theme.palette.edge }
                LabelButton {
                    symbol: "local/monitor"; text: "Screen"
                    onClicked: Capture.takeScreen()
                }
                ControlButton {
                    symbol: "window-close"
                    onClicked: Capture.cancel()
                }
            }
        }
    }
}
