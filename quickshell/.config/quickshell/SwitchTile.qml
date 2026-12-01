import QtQuick
import QtQuick.Effects

// A quick switch in the control centre (Wi-Fi, Bluetooth). Its icon sits on a disc that is the
// switch, its name and what it is doing beside it; the rest of the tile opens its panel. Switching on
// spreads the tone as a circle from the disc until it fills the tile, and the icon bounces;
// switching off draws the circle back. While busy (connecting, pairing) the tone pulses.
// Keyboard: Space switches, Enter opens the panel.
FocusScope {
    id: root
    property string symbol: ""
    property string title: ""
    property string detail: ""
    property bool on: false
    property bool busy: false
    property bool available: true
    // Bluetooth's icon turns filled while on; Wi-Fi's keeps its level outline.
    property bool fillIcon: false
    property color tone: Theme.toneFor(root)
    signal toggled()
    signal opened()
    // The sheet's key scope: Escape and Tab reach the sheet from any control in here.
    property Item keyScope: null
    Keys.forwardTo: keyScope ? [keyScope] : []
    activeFocusOnTab: true
    Accessible.role: Accessible.CheckBox
    Accessible.checkable: true
    Accessible.checked: on
    Accessible.name: title + " · " + detail
    Accessible.onToggleAction: if (available) toggled()
    Accessible.onPressAction: opened()
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Space && available) { discPress.to(1, Theme.springs.press, -2.4); toggled(); }
        else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) opened();
        else return;
        event.accepted = true;
    }
    // The disc: where the switch is, and where the tone spreads from.
    readonly property real discSize: 30
    readonly property point origin: Qt.point(9 + discSize / 2, height / 2)
    readonly property real far: Math.hypot(Math.max(origin.x, width - origin.x), Math.max(origin.y, height - origin.y)) + 2
    property bool seeded: false
    Component.onCompleted: { reveal.jump(on ? 4096 : 0); seeded = true; }
    onOnChanged: {
        if (!seeded) return;
        if (!visible || !Window.window || !Window.window.visible) { reveal.jump(on ? 4096 : 0); return; }
        if (on) {
            if (reveal.value > far) reveal.jump(0);
            reveal.to(far, Theme.springs.reveal);
            bounce.to(1, Theme.springs.bounce, 3.6);
        } else {
            reveal.jump(Math.min(reveal.value, far));
            reveal.to(0, Theme.springs.reveal);
        }
    }
    Spring { id: reveal; value: 0; epsilon: .2 }
    Spring { id: press; value: 1; target: 1; epsilon: .0005 }
    Spring { id: discPress; value: 1; target: 1; epsilon: .0005 }
    Spring { id: bounce; value: 1; target: 1; epsilon: .0005 }
    implicitHeight: 64
    scale: press.value
    opacity: available ? 1 : Theme.disabledOpacity
    component Face: Item {
        id: face
        property color ink
        property color soft
        property color iconInk: ink
        // The disc's wash: the text colour off the tone, a dark one on it.
        property color wash
        property bool filled: false
        Rectangle {
            x: root.origin.x - width / 2; y: root.origin.y - height / 2
            width: root.discSize; height: width; radius: width / 2
            scale: discPress.value
            color: Theme.fade(face.wash, discArea.pressed ? .20 : discArea.containsMouse ? .16 : .10)
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
            SymbolIcon {
                anchors.centerIn: parent
                width: 18; height: 18
                name: root.symbol; filled: face.filled; ink: face.iconInk
                scale: bounce.value
            }
        }
        Column {
            x: 9 + root.discSize + 10; anchors.verticalCenter: parent.verticalCenter
            width: parent.width - x - 12
            spacing: 1
            UiText { width: parent.width; text: root.title; role: "label"; strong: true; color: face.ink; elide: Text.ElideRight }
            UiText { width: parent.width; text: root.detail; role: "supporting"; color: face.soft; elide: Text.ElideRight }
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: Theme.cardRadius
        color: Theme.palette.card
        border.width: 1
        border.color: Theme.fade(Theme.palette.text, .05)
    }
    // The panel's wash: the tile, except while the pointer is on the disc.
    Rectangle {
        anchors.fill: parent
        radius: Theme.cardRadius
        color: Theme.fade(Theme.palette.text, body.containsMouse && !discArea.containsMouse && !root.on ? Theme.hoverAlpha : 0)
        Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
    }
    Face {
        anchors.fill: parent
        ink: Theme.palette.bright; soft: Theme.palette.muted; iconInk: Theme.palette.muted; wash: Theme.palette.text
    }
    // The tone layer, cut to a circle while the reveal runs.
    Item {
        id: toneLayer
        anchors.fill: parent
        visible: reveal.value > .5
        readonly property bool cut: reveal.value < root.far
        layer.enabled: cut
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: circle
            maskThresholdMin: .5
            maskSpreadAtMin: 1
        }
        Rectangle { anchors.fill: parent; radius: Theme.cardRadius; color: root.tone }
        Rectangle {
            anchors.fill: parent
            radius: Theme.cardRadius
            color: Theme.fade(Theme.palette.onAccent, body.containsMouse && !discArea.containsMouse ? .10 : 0)
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
        }
        Face {
            anchors.fill: parent
            ink: Theme.palette.onAccent; soft: Theme.fade(Theme.palette.onAccent, .72); wash: Theme.palette.onAccent
            filled: root.fillIcon
        }
        SequentialAnimation on opacity {
            running: root.busy && root.on
            loops: Animation.Infinite
            NumberAnimation { to: .62; duration: 750; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1; duration: 750; easing.type: Easing.InOutSine }
            onRunningChanged: if (!running) calm.start()
        }
        NumberAnimation { id: calm; target: toneLayer; property: "opacity"; to: 1; duration: 200; easing.type: Easing.OutCubic }
    }
    Item {
        id: circle
        anchors.fill: parent
        visible: false
        layer.enabled: true
        Rectangle {
            x: root.origin.x - width / 2; y: root.origin.y - height / 2
            width: Math.max(0, reveal.value * 2); height: width; radius: width / 2
            antialiasing: true
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: Theme.cardRadius
        color: "transparent"
        border.width: root.activeFocus && root.focusReason !== Qt.MouseFocusReason ? Theme.focusWidth : 0
        border.color: Theme.palette.focus
    }
    MouseArea {
        id: body
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: press.to(.96, Theme.springs.press)
        onReleased: press.to(1, Theme.springs.press)
        onCanceled: press.to(1, Theme.springs.press)
        onClicked: root.opened()
    }
    MouseArea {
        id: discArea
        // A little larger than the disc, so it is easy to hit.
        x: root.origin.x - width / 2; y: root.origin.y - height / 2
        width: root.discSize + 8; height: width
        hoverEnabled: true
        enabled: root.available
        cursorShape: Qt.PointingHandCursor
        onPressed: discPress.to(.88, Theme.springs.press)
        onReleased: discPress.to(1, Theme.springs.press)
        onCanceled: discPress.to(1, Theme.springs.press)
        onClicked: root.toggled()
    }
}
