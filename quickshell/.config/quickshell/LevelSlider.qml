import QtQuick

// A level as a thick bar (volume, microphone, brightness, an app): the filled part in the tone,
// the icon inside at the start and the figure inside at the far end (or right after the icon, on
// the control centre's main page), no knob. A tap sets the level there, a tap on the icon end
// toggles mute when the level can be muted, and the wheel steps it.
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
    // The figure right after the icon instead of at the far end.
    property bool figureLeads: false
    // Instead of the icon, a larger start (an app's row): a component with a `color ink` property,
    // drawn in each ink like the rest.
    property Component leading: null
    // The icon for a value: a function from the value shown to a SymbolIcon name.
    property var symbolFor: value => ""
    property int stepSize: 5
    // What the level belongs to (a device). A tap writes only to the one it was pressed on.
    property var context: null
    signal moved(real value, var target)
    // The sheet's key scope: Escape and Tab reach the sheet from any control in here.
    property Item keyScope: null
    Keys.forwardTo: keyScope ? [keyScope] : []
    signal muteToggled()
    readonly property real range: Math.max(1e-6, to - from)
    readonly property real current: display.value
    readonly property real position: Math.max(0, Math.min(1, (current - from) / range))
    // The figure for a value (a percentage unless given).
    property var figureFor: value => Math.round(value) + "%"
    readonly property string figure: figureFor(current)
    readonly property string symbol: symbolFor(current)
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
        else display.to(level, Theme.springs.move);
    }
    onLevelChanged: follow()
    // A device that comes back (or reports its first reading) shows its level at once.
    onAvailableChanged: if (available) display.jump(level)
    Component.onCompleted: display.jump(level)
    function set(value: real, target: var): void {
        display.to(clamp(value), Theme.springs.move);
        settle.restart();
        moved(clamp(value), target);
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
    // A wheel notch (120 units) steps the level; a touchpad's small deltas add up to one. On a page
    // that scrolls (`wheelOnFocus`), the wheel scrolls the page until the bar is clicked or tabbed into.
    property bool wheelOnFocus: false
    property real wheelDelta: 0
    function wheel(delta: real): void {
        wheelDelta += delta;
        const steps = Math.trunc(wheelDelta / 120);
        if (!steps) return;
        wheelDelta -= steps * 120;
        const next = clamp(Math.round(display.target) + steps * stepSize);
        if (next !== Math.round(display.target)) set(next, context);
    }
    MouseArea {
        id: pointer
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        property var target: null
        onPressed: { root.forceActiveFocus(Qt.MouseFocusReason); target = root.context; }
        onClicked: mouse => {
            if (root.canMute && mouse.x < 36) root.muteToggled();
            else if (root.context === target) root.set(root.from + mouse.x / Math.max(1, root.width) * root.range, target);
        }
        onWheel: event => {
            event.accepted = !root.wheelOnFocus || root.activeFocus;
            if (event.accepted) root.wheel(event.angleDelta.y || -event.angleDelta.x);
        }
    }
    // The face: the groove, the fill and the content drawn twice, once over the groove and once in
    // the fill's ink, so the colour flips exactly where the fill ends.
    component Content: Item {
        id: content
        property color ink
        SymbolIcon {
            id: icon
            visible: !root.leading
            x: root.figureLeads ? 11 : 10; anchors.verticalCenter: parent.verticalCenter
            width: Theme.iconSize; height: width
            weight: "bold"
            name: root.symbol; ink: content.ink
        }
        Loader {
            active: !!root.leading
            x: 9; anchors.verticalCenter: parent.verticalCenter
            width: parent.width - 9 - 12 - figure.width - 8
            sourceComponent: root.leading
            onLoaded: item.ink = Qt.binding(() => content.ink)
        }
        UiText {
            id: figure
            x: root.figureLeads ? icon.x + icon.width + 9 : parent.width - 12 - width
            anchors.verticalCenter: parent.verticalCenter
            text: root.figure
            numeric: true; role: "label"
            color: content.ink
        }
    }
    Item {
        id: face
        anchors.fill: parent
        Rectangle {
            anchors.fill: parent
            radius: Theme.cardRadius
            color: Theme.fade(Theme.palette.text, pointer.containsMouse ? .15 : .10)
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
        }
        Content { anchors.fill: parent; ink: Theme.palette.text }
        Item {
            id: filled
            width: parent.width * root.position; height: parent.height
            clip: true
            Item {
                width: face.width; height: face.height
                Rectangle {
                    anchors.fill: parent
                    radius: Theme.cardRadius
                    color: root.muted ? Theme.fade(Theme.palette.muted, .26) : root.tone
                    Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionPopup } }
                }
                Content { anchors.fill: parent; ink: root.muted ? Theme.palette.text : Theme.palette.onAccent }
            }
        }
        Rectangle {
            anchors.fill: parent
            radius: Theme.cardRadius
            color: "transparent"
            border.width: root.activeFocus && root.focusReason !== Qt.MouseFocusReason ? Theme.focusWidth : 0
            border.color: Theme.palette.focus
        }
    }
}
