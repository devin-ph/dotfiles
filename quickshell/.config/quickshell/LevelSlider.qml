pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Widgets

// A recessed tactile ceramic level slider (volume, microphone, brightness, app stream):
// recessed pill groove with inner top shadow & hairline rim, smooth accent fill gliding along
// Theme.springs.glide, organic ceramic dewdrop bead at the leading edge, clickable leading mute
// icon, and crisp monospace readout.
// Optionally renders as a complete tactile slider card when `headerLabel` is provided (clickable
// inline `<label> · <detail> ›` header opening its sub-panel, plus right-aligned `%` / `Muted`).
FocusScope {
    id: root
    // The level the backend reports. Only the user's own changes are written back: for a moment
    // after one, the bar shows the user's value, not the backend's.
    property real level: 0
    property real from: 0
    property real to: 100
    property color tone: Theme.toneFor(root)
    property bool muted: false
    property bool canMute: false
    property bool available: true
    // The figure right after the icon instead of at the far end (standalone mode).
    property bool figureLeads: false
    // Instead of the icon, a larger start (an app's row): a component with a `color ink` property,
    // drawn in each ink like the rest.
    property Component leading: null
    // The icon for a value: a function from the value shown to a SymbolIcon name.
    property var symbolFor: value => ""
    property int stepSize: 5
    // What the level belongs to (a device). A tap writes only to the one it was pressed on.
    property var context: null
    // Optional inline card header (e.g. "Volume" / "Speakers" -> opens Output panel).
    property string headerLabel: ""
    property string headerDetail: ""
    readonly property bool hasHeader: headerLabel.length > 0
    signal headerClicked()
    signal moved(real value, var target)
    // The sheet's key scope: Escape and Tab reach the sheet from any control in here.
    property Item keyScope: null
    Keys.forwardTo: keyScope ? [keyScope] : []
    signal muteToggled()

    readonly property real range: Math.max(1e-6, to - from)
    readonly property real current: display.value
    readonly property real position: Math.max(0, Math.min(1, (current - from) / range))
    readonly property string figure: Math.round(current) + "%"
    readonly property string symbol: symbolFor(current)

    implicitHeight: hasHeader ? 79 : 34
    activeFocusOnTab: true
    enabled: available
    opacity: available ? 1 : Theme.disabledOpacity
    Accessible.role: Accessible.Slider
    Accessible.onIncreaseAction: root.nudge(stepSize)
    Accessible.onDecreaseAction: root.nudge(-stepSize)

    function clamp(value: real): real { return Math.max(from, Math.min(to, value)); }
    function follow(): void {
        if (!available || settle.running) return;
        if (Math.abs(level - display.target) < 1e-6) return;
        if (Math.abs(level - display.value) <= 1.5) display.jump(level);
        else display.to(level, Theme.springs.glide);
    }
    onLevelChanged: follow()
    // A device that comes back (or reports its first reading) shows its level at once.
    onAvailableChanged: if (available) display.jump(level)
    Component.onCompleted: display.jump(level)
    function set(value: real, target: var): void {
        const clamped = clamp(value);
        display.to(clamped, Theme.springs.glide);
        settle.restart();
        moved(clamped, target);
    }
    function nudge(delta: real): void { set(Math.round(display.target) + delta, context); }
    Spring { id: display; epsilon: .05 }
    Timer { id: settle; interval: 700; onTriggered: root.follow() }
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Up || event.key === Qt.Key_Right) nudge(stepSize);
        else if (event.key === Qt.Key_Down || event.key === Qt.Key_Left) nudge(-stepSize);
        else if (event.key === Qt.Key_Home) set(from, context);
        else if (event.key === Qt.Key_End) set(to, context);
        else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && canMute) muteToggled();
        else { event.accepted = false; return; }
        event.accepted = true;
    }
    // A wheel notch (120 units) steps the level; a touchpad's small deltas add up to one.
    property real wheelDelta: 0
    function wheel(delta: real): void {
        wheelDelta += delta;
        const steps = Math.trunc(wheelDelta / 120);
        if (!steps) return;
        wheelDelta -= steps * 120;
        const next = clamp(Math.round(display.target) + steps * stepSize);
        if (next !== Math.round(display.target)) set(next, context);
    }

    // Card surface when header mode is active.
    Rectangle {
        visible: root.hasHeader
        anchors.fill: parent
        radius: Theme.cardRadius
        color: Theme.palette.card
    }

    // Inline clickable header (`Volume · Speakers ›`) + crisp monospace `%` / `Muted`.
    Item {
        id: headerRow
        visible: root.hasHeader
        x: 12; y: 10
        width: Math.max(0, parent.width - 24)
        height: 22
        Item {
            id: headerTrigger
            x: -4; y: 0
            height: parent.height
            readonly property real maxWidth: Math.max(40, headerRow.width - readout.implicitWidth - 10)
            width: Math.min(maxWidth, headerLabelText.implicitWidth
                + (headerDetailText.visible ? 4 + headerDetailText.implicitWidth : 0)
                + 6 + headerChevron.width + 10)
            Rectangle {
                anchors.fill: parent
                radius: 7
                color: Theme.fade(Theme.palette.text, headerMouse.pressed ? Theme.pressedAlpha : headerMouse.containsMouse ? Theme.hoverAlpha : 0)
                Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
            }
            Row {
                anchors.left: parent.left; anchors.leftMargin: 4
                anchors.right: parent.right; anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
                UiText {
                    id: headerLabelText
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.headerLabel
                    role: "body"; strong: true
                    color: Theme.palette.bright
                }
                UiText {
                    id: headerDetailText
                    visible: root.headerDetail.length > 0
                    anchors.verticalCenter: parent.verticalCenter
                    readonly property real avail: Math.max(0, headerTrigger.width - headerLabelText.implicitWidth - headerChevron.width - 22)
                    width: Math.min(implicitWidth, avail)
                    text: "· " + root.headerDetail
                    role: "supporting"
                    color: Theme.palette.muted
                    elide: Text.ElideRight
                }
                SymbolIcon {
                    id: headerChevron
                    anchors.verticalCenter: parent.verticalCenter
                    width: 12; height: 12
                    name: "local/caret-right"
                    ink: headerMouse.containsMouse ? Theme.palette.text : Theme.palette.muted
                    transform: Translate {
                        x: headerMouse.containsMouse ? 2 : 0
                        Behavior on x { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveGlass } }
                    }
                }
            }
            MouseArea {
                id: headerMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.headerClicked()
            }
        }
        UiText {
            id: readout
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: root.muted ? "Muted" : root.figure
            numeric: !root.muted; role: "supporting"; strong: true
            color: root.muted ? Theme.palette.muted : Theme.palette.text
        }
    }

    // The face: recessed ceramic groove, clipped accent fill, dual-ink icon/figure, dewdrop bead.
    component Content: Item {
        id: content
        property color ink
        SymbolIcon {
            id: icon
            visible: !root.leading
            x: root.hasHeader ? 9 : (root.figureLeads ? 13 : 12)
            anchors.verticalCenter: parent.verticalCenter
            width: root.hasHeader ? 15 : Theme.iconSize; height: width
            name: root.symbol; ink: content.ink
        }
        Loader {
            active: !!root.leading
            x: 11; anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 11 - 14 - figure.width - 8
            sourceComponent: root.leading
            onLoaded: item.ink = Qt.binding(() => content.ink)
        }
        UiText {
            id: figure
            visible: !root.hasHeader
            x: root.figureLeads ? icon.x + icon.width + 9 : parent.width - 14 - width
            anchors.verticalCenter: parent.verticalCenter
            text: root.figure
            numeric: true; role: "label"
            color: content.ink
        }
    }

    Item {
        id: trackHost
        x: root.hasHeader ? 12 : 0
        y: root.hasHeader ? 40 : 0
        width: root.hasHeader ? Math.max(0, root.width - 24) : root.width
        height: root.hasHeader ? 28 : root.height

        readonly property real pad: root.hasHeader ? 3 : 2

        ClippingRectangle {
            id: face
            anchors.fill: parent
            radius: height / 2
            color: Theme.isLight
                ? Theme.fade(Theme.palette.text, pointer.containsMouse ? .13 : .10)
                : Theme.fade(Theme.palette.shadow, pointer.containsMouse ? .42 : .48)
            border.width: 1
            border.color: Theme.fade(Theme.palette.text, Theme.isLight ? .08 : .10)
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }

            // Whisper top inner shadow + delicate bottom highlight rim for recessed ceramic depth.
            Rectangle {
                anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                height: 5
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Theme.fade(Theme.palette.shadow, Theme.isLight ? .14 : .42) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }
            Rectangle {
                anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
                height: 1
                color: Theme.fade(Theme.isLight ? "#ffffff" : Theme.palette.bright, Theme.isLight ? .44 : .06)
            }

            Content { anchors.fill: parent; ink: Theme.palette.text }

            // Clipped accent fill nested cleanly inside the recessed well.
            Item {
                id: fillSlot
                x: trackHost.pad; y: trackHost.pad
                width: Math.max(0, face.width - trackHost.pad * 2)
                height: Math.max(0, face.height - trackHost.pad * 2)
                Item {
                    id: filled
                    width: fillSlot.width * root.position
                    height: fillSlot.height
                    clip: true
                    Item {
                        x: -trackHost.pad; y: -trackHost.pad
                        width: face.width; height: face.height
                        Rectangle {
                            x: trackHost.pad; y: trackHost.pad
                            width: fillSlot.width; height: fillSlot.height
                            radius: height / 2
                            color: root.muted ? Theme.fade(Theme.palette.muted, .38) : root.tone
                            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionPopup } }
                        }
                        Content {
                            anchors.fill: parent
                            ink: root.muted ? Theme.palette.text : Theme.palette.onAccent
                        }
                    }
                    // Organic ceramic dewdrop tip bead riding inside the leading edge of the fill.
                    Rectangle {
                        id: dewdrop
                        readonly property real clearLeft: root.leading ? 32 : 30
                        readonly property real edgeFade: Math.max(0, Math.min(1, (filled.width - clearLeft) / 14))
                        readonly property real labelClear: !root.hasHeader && !root.figureLeads && filled.width > fillSlot.width - 54
                            ? Math.max(0, (fillSlot.width - 40 - filled.width) / 14) : 1
                        anchors.verticalCenter: parent.verticalCenter
                        x: Math.max(4, filled.width - width - 4)
                        width: pointer.pressed ? 11 : 10
                        height: Math.max(12, parent.height - 6)
                        radius: width / 2
                        color: root.muted
                            ? Theme.fade(Theme.palette.surface, .72)
                            : (Theme.isLight ? Theme.palette.surface : Theme.palette.bright)
                        border.width: 1
                        border.color: Theme.fade(root.muted ? Theme.palette.muted : root.tone, .36)
                        opacity: edgeFade * labelClear * (pointer.containsMouse || pointer.pressed ? .98 : .88)
                        visible: opacity > 0.01
                        Spring { id: dropScale; value: 1; target: 1; epsilon: .0005 }
                        scale: dropScale.value
                        Connections {
                            target: pointer
                            function onPressedChanged(): void { dropScale.to(pointer.pressed ? 1.1 : 1, Theme.springs.press); }
                        }
                        Behavior on width { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveGlass } }
                        Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
                        Rectangle {
                            z: -1
                            anchors.centerIn: parent
                            anchors.verticalCenterOffset: 1
                            width: parent.width + 3; height: parent.height + 3
                            radius: width / 2
                            color: Theme.fade(Theme.palette.shadow, Theme.isLight ? .18 : .34)
                        }
                    }
                }
            }
        }

        MouseArea {
            id: pointer
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            property var target: null
            property real pressX: 0
            property bool dragged: false
            onPressed: mouse => {
                root.forceActiveFocus(Qt.MouseFocusReason);
                target = root.context;
                pressX = mouse.x;
                dragged = false;
            }
            onPositionChanged: mouse => {
                if (!pressed || root.context !== target) return;
                if (!dragged && Math.abs(mouse.x - pressX) > 4) dragged = true;
                if (dragged) root.set(root.from + mouse.x / Math.max(1, trackHost.width) * root.range, target);
            }
            onClicked: mouse => {
                if (dragged) return;
                if (root.canMute && mouse.x < 34) root.muteToggled();
                else if (root.context === target) root.set(root.from + mouse.x / Math.max(1, trackHost.width) * root.range, target);
            }
            onWheel: event => { root.wheel(event.angleDelta.y || -event.angleDelta.x); event.accepted = true; }
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: root.hasHeader ? Theme.cardRadius : height / 2
        color: "transparent"
        border.width: root.activeFocus && root.focusReason !== Qt.MouseFocusReason ? Theme.focusWidth : 0
        border.color: Theme.palette.focus
    }
}
