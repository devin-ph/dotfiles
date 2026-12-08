pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

// The capture overlay (GLOSSARY: Capture overlay): the frozen frame of the screen, full screen in
// layer q0-capture with exclusive keyboard focus for Escape. The layer is opaque, so Hyprland has
// nothing to blur behind its glass: the overlay blurs the frozen frame itself and lays it under the
// toolbar and the label (FrostPatch), so they read as frosted glass like every other surface. Region
// mode dims everything but the rectangle being dragged and shows its size; window mode outlines
// the window under the pointer and names it. The toolbar at the bottom switches between capturing
// and recording, picks region or window, takes the whole screen and cancels; set to record, the
// overlay turns red and the recording's sound switches slide out beside the toolbar.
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
    readonly property var hovered: Capture.mode === "window" && !barHover.hovered && !soundHover.hovered ? Capture.windowAt(pointer.x, pointer.y) : null
    // Red while set to record, as the bar's recording control is.
    readonly property color accent: Capture.record ? Theme.palette.critical : Theme.palette.primary
    // The lit rectangle: the drag, the hovered window, or nothing (all dimmed).
    readonly property rect lit: Capture.mode === "region" ? (dragging ? selection : Qt.rect(0, 0, 0, 0))
        : hovered ? Qt.rect(hovered.x, hovered.y, hovered.w, hovered.h) : Qt.rect(0, 0, 0, 0)
    onVisibleChanged: { dragging = false; if (visible) keys.forceActiveFocus(); }

    Item {
        id: keys
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: Capture.cancel()
        // The frame blurred, under the frame itself: only the FrostPatch windows show it.
        MultiEffect {
            id: frost
            anchors.fill: parent
            source: frozen
            blurEnabled: true
            blur: 1
            blurMax: 64
        }
        Image {
            id: frozen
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
            color: Capture.mode === "window" ? Theme.fade(root.accent, .08) : "transparent"
            border.width: 2
            border.color: root.accent
            radius: Capture.mode === "window" ? Theme.windowRadius + 1 : 0
        }
        // Region size, or the hovered window's app and title.
        FrostPatch {
            backdrop: frost
            visible: label.visible
            x: label.x; y: label.y; width: label.width; height: label.height
            radius: label.radius
            area: Qt.rect(x, y, width, height)
        }
        GlassSurface {
            id: label
            visible: root.lit.width > 0
            material: "veil"
            radius: Theme.controlRadius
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
        // The toolbar: a glass capsule at the bottom centre with inline labels (zero hover Hints):
        // capture or record, region or window, the whole screen at once, cancel. It never changes
        // width: recording's sound switches sit in a pill of their own that slides out beside it.
        Item {
            id: toolbar
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 36
            width: bar.width; height: bar.height
            opacity: root.dragging ? .25 : 1
            Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
            FrostPatch {
                backdrop: frost
                width: bar.width; height: bar.height
                radius: bar.radius
                area: Qt.rect(toolbar.x, toolbar.y, width, height)
            }
            GlassSurface {
                id: bar
                material: "veil"
                shadow: true
                radius: Theme.sheetRadius
                width: tools.implicitWidth + 14; height: tools.implicitHeight + 14
                HoverHandler { id: barHover }
                Row {
                    id: tools
                    anchors.centerIn: parent
                    spacing: 8
                    IconTrack {
                        model: [{key: "capture", symbol: "local/camera", label: "Capture"},
                            // One recording at a time.
                            {key: "record", symbol: "local/video-camera", label: "Record", enabled: !Recorder.recording && !Recorder.starting}]
                        current: Capture.record ? "record" : "capture"
                        accent: root.accent
                        onChosen: key => Capture.record = key === "record"
                    }
                    IconTrack {
                        model: [{key: "region", symbol: "local/selection", label: "Region"},
                            {key: "window", symbol: "local/app-window", label: "Window"}]
                        current: Capture.mode
                        accent: root.accent
                        onChosen: key => Capture.mode = key
                    }
                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4
                        LabelButton {
                            implicitHeight: 36
                            symbol: "local/monitor"
                            label: "Screen"
                            Accessible.name: "Screen"
                            onClicked: Capture.takeScreen()
                        }
                        ControlButton {
                            implicitWidth: 36; implicitHeight: 36
                            symbol: "window-close"
                            Accessible.name: "Cancel"
                            onClicked: Capture.cancel()
                        }
                    }
                }
            }
            // The recording's sound, off until switched on: system audio and the microphone.
            FrostPatch {
                backdrop: frost
                visible: sound.visible; opacity: sound.opacity
                x: sound.x; width: sound.width; height: sound.height
                radius: sound.radius
                area: Qt.rect(toolbar.x + x, toolbar.y, width, height)
            }
            GlassSurface {
                id: sound
                material: "veil"
                shadow: true
                radius: Theme.sheetRadius
                width: switches.implicitWidth + 14; height: bar.height
                Follow { id: soundX; goal: bar.width + (Capture.record ? 10 : -sound.width / 2); spec: Theme.springs.glide }
                x: soundX.value
                opacity: Capture.record ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Theme.motionPopup; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveGlass } }
                HoverHandler { id: soundHover }
                Row {
                    id: switches
                    anchors.centerIn: parent
                    spacing: 4
                    LabelButton {
                        implicitHeight: 36
                        symbol: Capture.systemAudio ? "audio-volume-high" : "audio-volume-muted"
                        label: "Audio"
                        Accessible.name: "System audio"
                        accent: root.accent
                        selected: Capture.systemAudio
                        onClicked: Capture.systemAudio = !Capture.systemAudio
                    }
                    LabelButton {
                        implicitHeight: 36
                        symbol: Capture.microphone ? "audio-input-microphone" : "microphone-sensitivity-muted"
                        label: "Mic"
                        Accessible.name: "Microphone"
                        accent: root.accent
                        selected: Capture.microphone
                        onClicked: Capture.microphone = !Capture.microphone
                    }
                }
            }
        }
    }
}
