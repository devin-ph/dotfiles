import QtQuick

// A level as a thick bar (volume, brightness): the filled part in the tone, the icon inside at
// the start end and the figure inside at the far end, no knob. It drags from anywhere, relative
// to where it was pressed; a tap jumps there, and a tap on the icon end toggles mute when the
// level can be muted. Past either end it stretches like rubber and springs back.
FocusScope {
    id: root
    // The level the backend reports. Only the user's own movements are written back: while a
    // drag runs and for a moment after it, the bar shows the user's value, not the backend's.
    property real level: 0
    property real from: 0
    property real to: 100
    property bool vertical: false
    property color tone: Theme.toneFor(root)
    property bool muted: false
    property bool canMute: false
    property bool available: true
    // Instead of the icon, a larger start (an app's row): a component with a `color ink` property,
    // drawn in each ink like the rest.
    property Component leading: null
    // The icon for a value: a function from the value shown to a SymbolIcon name.
    property var symbolFor: value => ""
    property int stepSize: 5
    // What the level belongs to (a device). A drag writes only to the one it started on.
    property var context: null
    // Off for a level that should change only once the drag ends (the playback position).
    property bool live: true
    signal moved(real value, var target)
    // The sheet's key scope: Escape and Tab reach the sheet from any control in here.
    property Item keyScope: null
    Keys.forwardTo: keyScope ? [keyScope] : []
    signal muteToggled()
    // Holding the bar (or a right click, or Shift+Enter) asks for more: the volume's Output panel.
    property bool canHold: false
    signal held()
    readonly property real range: Math.max(1e-6, to - from)
    readonly property real current: display.value
    readonly property real position: Math.max(0, Math.min(1, (current - from) / range))
    // Where the fill starts (the balance fills from its centre) and how the figure reads.
    property real origin: from
    property var format: value => Math.round(value) + "%"
    readonly property real originPosition: Math.max(0, Math.min(1, (origin - from) / range))
    readonly property string figure: format(current)
    readonly property string symbol: symbolFor(current)
    readonly property real length: vertical ? height : width
    activeFocusOnTab: true
    enabled: available
    opacity: available ? 1 : Theme.disabledOpacity
    Accessible.role: Accessible.Slider
    Accessible.onIncreaseAction: root.nudge(stepSize)
    Accessible.onDecreaseAction: root.nudge(-stepSize)
    function clamp(value: real): real { return Math.max(from, Math.min(to, value)); }
    function follow(): void {
        if (!available || pointer.pressed || settle.running) return;
        if (Math.abs(level - display.target) < 1e-6) return;
        if (Math.abs(level - display.value) <= 1.5) display.jump(level);
        else display.to(level, Theme.springs.slider);
    }
    onLevelChanged: follow()
    // A device that comes back (or reports its first reading) shows its level at once.
    onAvailableChanged: if (available) display.jump(level)
    Component.onCompleted: display.jump(level)
    function set(value: real, target: var): void {
        display.to(clamp(value), Theme.springs.slider);
        settle.restart();
        moved(clamp(value), target);
    }
    function nudge(delta: real): void { set(Math.round(display.target) + delta, context); }
    Spring { id: display; epsilon: .05 }
    // Rubber band: how far past an end the bar is stretched, in pixels (signed: past the top end
    // is positive).
    Spring { id: stretch; epsilon: .05 }
    // While held still, the bar swells slowly; at the hold it springs back and asks for more.
    Spring { id: swell; value: 1; target: 1; epsilon: .0005 }
    Timer {
        id: hold
        interval: 450
        onTriggered: { pointer.holding = true; swell.to(1, Theme.springs.press, -1.2); root.held(); }
    }
    Timer { id: settle; interval: 700; onTriggered: root.follow() }
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Up || event.key === Qt.Key_Right) nudge(stepSize);
        else if (event.key === Qt.Key_Down || event.key === Qt.Key_Left) nudge(-stepSize);
        else if (event.key === Qt.Key_Home) set(from, context);
        else if (event.key === Qt.Key_End) set(to, context);
        else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && (event.modifiers & Qt.ShiftModifier) && canHold) held();
        else if (event.key === Qt.Key_Menu && canHold) held();
        else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && canMute) muteToggled();
        else { event.accepted = false; return; }
        event.accepted = true;
    }
    function rubber(distance: real): real {
        const limit = 14, a = Math.abs(distance);
        return Math.sign(distance) * (1 - 1 / (a * .55 / limit + 1)) * limit;
    }
    MouseArea {
        id: pointer
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        acceptedButtons: root.canHold ? Qt.LeftButton | Qt.RightButton : Qt.LeftButton
        property bool holding: false
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        property real start: 0
        property real startValue: 0
        property bool dragged: false
        property var target: null
        function along(mouse: var): real { return root.vertical ? root.height - mouse.y : mouse.x; }
        onPressed: mouse => {
            root.forceActiveFocus(Qt.MouseFocusReason);
            holding = false;
            if (mouse.button === Qt.RightButton) { holding = true; root.held(); return; }
            if (root.canHold) { hold.restart(); swell.to(1.04, Theme.springs.swell); }
            start = along(mouse); startValue = display.value; dragged = false; target = root.context;
        }
        onPositionChanged: mouse => {
            if (!pressed) return;
            const d = along(mouse) - start;
            if (holding || (!dragged && Math.abs(d) < 3)) return;
            if (!dragged) { hold.stop(); swell.to(1, Theme.springs.press); }
            dragged = true;
            const raw = startValue + d / Math.max(1, root.length) * root.range;
            const value = root.clamp(raw);
            display.jump(value);
            stretch.jump(root.rubber((raw - value) / root.range * root.length));
            if (root.live && root.context === target) root.moved(value, target);
        }
        onReleased: mouse => {
            hold.stop();
            if (holding) return;
            swell.to(1, Theme.springs.press);
            if (!dragged) {
                const a = along(mouse);
                if (root.canMute && a < (root.vertical ? 44 : 36)) root.muteToggled();
                else if (root.context === target) root.set(root.from + a / Math.max(1, root.length) * root.range, target);
            } else {
                if (!root.live && root.context === target) root.moved(display.value, target);
                settle.restart();
            }
            stretch.to(0, Theme.springs.slider);
        }
        onCanceled: { hold.stop(); swell.to(1, Theme.springs.press); settle.restart(); stretch.to(0, Theme.springs.slider); }
    }
    // The face: the groove, the fill and the content drawn twice, once over the groove and once in
    // the fill's ink, so the colour flips exactly where the fill ends.
    component Content: Item {
        id: content
        property color ink
        SymbolIcon {
            visible: !root.leading
            x: root.vertical ? 12 : 10
            y: root.vertical ? parent.height - 12 - height : (parent.height - height) / 2
            width: root.vertical ? 20 : Theme.iconSize; height: width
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
        RollingNumber {
            id: figure
            x: root.vertical ? 12 : parent.width - 12 - width
            y: root.vertical ? 12 : (parent.height - height) / 2
            text: root.vertical ? root.figure : root.figure.padStart(4, " ")
            numeric: true; role: "label"; pixelSize: root.vertical ? 13 : 12
            color: content.ink
        }
    }
    Item {
        id: face
        anchors.fill: parent
        scale: swell.value
        readonly property real amount: Math.abs(stretch.value) / Math.max(1, root.length)
        transform: Scale {
            origin.x: root.vertical ? face.width / 2 : stretch.value < 0 ? face.width : 0
            origin.y: root.vertical ? (stretch.value < 0 ? 0 : face.height) : face.height / 2
            xScale: root.vertical ? 1 - face.amount * .9 : 1 + face.amount
            yScale: root.vertical ? 1 + face.amount : 1 - face.amount * .9
        }
        Rectangle {
            anchors.fill: parent
            radius: Theme.cardRadius
            color: Theme.fade(Theme.palette.text, pointer.containsMouse ? .15 : .10)
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
        }
        Content { anchors.fill: parent; ink: Theme.palette.text }
        Item {
            id: filled
            x: root.vertical ? 0 : parent.width * Math.min(root.originPosition, root.position)
            y: root.vertical ? parent.height - height : 0
            width: root.vertical ? parent.width : parent.width * Math.abs(root.position - root.originPosition)
            height: root.vertical ? parent.height * root.position : parent.height
            clip: true
            Item {
                x: -filled.x; y: -filled.y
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
