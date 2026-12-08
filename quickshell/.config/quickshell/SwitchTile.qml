import QtQuick
import Quickshell.Widgets

// A split tactile ceramic quick-switch tile in the control centre (Wi-Fi, Bluetooth).
// Left zone (~48 px) houses a recessed/solid ceramic toggle disc that depresses and emits a
// Karesansui still-water ink ripple on toggle; a 1 px divider separates it from the right body
// carrying title, status detail, and a subtle chevron cue into the sub-panel (zero hover Hints).
// Keyboard: Space toggles, Enter opens the panel.
FocusScope {
    id: root
    property string symbol: ""
    property string title: ""
    property string detail: ""
    property bool on: false
    property bool busy: false
    property bool available: true
    // Retained for caller compatibility; SymbolIcon renders non-level icons in duotone when on.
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
        if (event.key === Qt.Key_Space && available) {
            emitRipple(origin.x, origin.y);
            discPress.to(.90, Theme.springs.press);
            discRelease.restart();
            toggled();
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            emitRipple(toggleWidth + (width - toggleWidth) / 2, height / 2);
            opened();
        } else return;
        event.accepted = true;
    }

    readonly property real toggleWidth: 48
    readonly property real discSize: 32
    readonly property point origin: Qt.point(toggleWidth / 2, height / 2)

    // Karesansui still-water ink ripple state.
    property point rippleOrigin: Qt.point(0, 0)
    property real rippleMax: 1
    function emitRipple(px: real, py: real): void {
        rippleOrigin = Qt.point(px, py);
        rippleMax = Math.hypot(Math.max(px, width - px), Math.max(py, height - py)) + 4;
        ripple.jump(0);
        ripple.to(1, Theme.springs.reveal);
    }

    property bool seeded: false
    Component.onCompleted: { wash.jump(on ? 1 : 0); seeded = true; }
    onOnChanged: {
        if (!seeded) return;
        if (!visible || !Window.window || !Window.window.visible) { wash.jump(on ? 1 : 0); return; }
        wash.to(on ? 1 : 0, Theme.springs.reveal);
    }

    Spring { id: wash; value: 0; epsilon: .002 }
    Spring { id: ripple; value: 1; target: 1; epsilon: .002 }
    Spring { id: press; value: 1; target: 1; epsilon: .0005 }
    Spring { id: discPress; value: 1; target: 1; epsilon: .0005 }
    Timer { id: discRelease; interval: 110; onTriggered: discPress.to(1, Theme.springs.press) }

    implicitHeight: 62
    scale: press.value
    opacity: available ? 1 : Theme.disabledOpacity

    // Base tonal card surface on Washi.
    Rectangle {
        anchors.fill: parent
        radius: Theme.cardRadius
        color: Theme.palette.card
    }

    // Soft mineral accent wash + delicate edge when on, gently breathing while busy.
    Rectangle {
        id: activeWash
        anchors.fill: parent
        radius: Theme.cardRadius
        color: Theme.fade(root.tone, Theme.selectedAlpha)
        border.width: 1
        border.color: Theme.fade(root.tone, .24)
        property real busyFactor: 1.0
        opacity: wash.value * busyFactor
        visible: opacity > 0.001
        SequentialAnimation on busyFactor {
            running: root.busy && root.on
            loops: Animation.Infinite
            NumberAnimation { to: .55; duration: 820; easing.type: Easing.InOutSine }
            NumberAnimation { to: 1.0; duration: 820; easing.type: Easing.InOutSine }
            onRunningChanged: if (!running) settlePulse.start()
        }
        NumberAnimation { id: settlePulse; target: activeWash; property: "busyFactor"; to: 1.0; duration: 220; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveGlass }
    }

    // Clipped split hover washes + Karesansui still-water ink ripple.
    ClippingRectangle {
        anchors.fill: parent
        radius: Theme.cardRadius
        color: "transparent"
        Rectangle {
            x: 0; y: 0; width: root.toggleWidth; height: parent.height
            color: Theme.fade(Theme.palette.text, discArea.containsMouse ? Theme.hoverAlpha : 0)
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
        }
        Rectangle {
            x: root.toggleWidth + 1; y: 0; width: Math.max(0, parent.width - x); height: parent.height
            color: Theme.fade(Theme.palette.text, bodyArea.containsMouse ? Theme.hoverAlpha : 0)
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
        }
        Rectangle {
            visible: ripple.value > 0.001 && ripple.value < 0.998
            x: root.rippleOrigin.x - width / 2
            y: root.rippleOrigin.y - height / 2
            width: Math.max(0, ripple.value * root.rippleMax * 2)
            height: width
            radius: width / 2
            color: Theme.fade(root.tone, 0.20 * (1 - ripple.value))
            border.width: 1
            border.color: Theme.fade(root.tone, 0.24 * (1 - ripple.value))
        }
    }

    // Left radio toggle zone: ceramic disc that blooms solid primary when on.
    Item {
        x: root.origin.x - root.discSize / 2
        y: root.origin.y - root.discSize / 2
        width: root.discSize; height: root.discSize
        scale: discPress.value
        // Subtle depth halo beneath active solid disc.
        Rectangle {
            visible: root.on
            anchors.centerIn: parent
            anchors.verticalCenterOffset: 2
            width: parent.width; height: parent.height
            radius: width / 2
            color: Theme.fade(root.tone, Theme.isLight ? .26 : .34)
        }
        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: root.on ? root.tone
                : Theme.isLight ? Theme.fade(Theme.palette.text, discArea.pressed ? .15 : .09)
                : Theme.fade(Theme.palette.shadow, discArea.pressed ? .52 : .42)
            border.width: root.on ? 0 : 1
            border.color: Theme.fade(Theme.palette.text, Theme.isLight ? .08 : .10)
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionPopup } }
            SymbolIcon {
                anchors.centerIn: parent
                width: 17; height: 17
                name: root.symbol
                filled: false
                ink: root.on ? Theme.palette.onAccent : Theme.palette.muted
            }
        }
    }

    // Subtle 1 px vertical divider separating radio toggle from panel body.
    Rectangle {
        x: root.toggleWidth
        y: 0
        width: 1; height: parent.height
        color: Theme.palette.divider
    }

    // Right body: bold title, truncated status detail, and subtle '>' caret cue.
    Column {
        x: root.toggleWidth + 11
        anchors.verticalCenter: parent.verticalCenter
        width: Math.max(0, parent.width - x - 26)
        spacing: 1
        UiText {
            width: parent.width
            text: root.title; role: "label"; strong: true
            color: Theme.palette.bright
            elide: Text.ElideRight
        }
        UiText {
            width: parent.width
            text: root.detail; role: "supporting"
            color: root.on ? root.tone : Theme.palette.muted
            elide: Text.ElideRight
        }
    }

    SymbolIcon {
        anchors.right: parent.right
        anchors.rightMargin: 9
        anchors.verticalCenter: parent.verticalCenter
        width: 12; height: 12
        name: "local/caret-right"
        ink: bodyArea.containsMouse ? Theme.palette.text : Theme.palette.muted
        transform: Translate {
            x: bodyArea.containsMouse ? 2 : 0
            Behavior on x { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveGlass } }
        }
    }

    // Keyboard focus ring only.
    Rectangle {
        anchors.fill: parent
        radius: Theme.cardRadius
        color: "transparent"
        border.width: root.activeFocus && root.focusReason !== Qt.MouseFocusReason ? Theme.focusWidth : 0
        border.color: Theme.palette.focus
    }

    MouseArea {
        id: discArea
        x: 0; y: 0
        width: root.toggleWidth; height: parent.height
        hoverEnabled: true
        enabled: root.available
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => {
            root.emitRipple(mouse.x, mouse.y);
            discPress.to(.90, Theme.springs.press);
        }
        onReleased: discPress.to(1, Theme.springs.press)
        onCanceled: discPress.to(1, Theme.springs.press)
        onClicked: root.toggled()
    }
    MouseArea {
        id: bodyArea
        x: root.toggleWidth + 1; y: 0
        width: Math.max(0, parent.width - x); height: parent.height
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: mouse => {
            root.emitRipple(bodyArea.x + mouse.x, mouse.y);
            press.to(.975, Theme.springs.press);
        }
        onReleased: press.to(1, Theme.springs.press)
        onCanceled: press.to(1, Theme.springs.press)
        onClicked: root.opened()
    }
}
