import QtQuick

// One switch of the power overlay. A `hold` tile runs only after it has been held for
// `holdDuration` (pointer, Enter or Space): a ring fills around it, and letting go early
// winds the ring back. Other tiles run on a click.
FocusScope {
    id: root
    property string symbol: ""
    property string category: "actions"
    property string label: ""
    property bool hold: true
    property bool showFocus: false
    // The bar's power control tone, which follows the palette (the error role is a fixed status hue).
    property color tone: Theme.palette.tonePower
    property int holdDuration: 800
    property real progress: 0
    property real entrance: 1
    readonly property bool holding: pointer.pressed || keyHeld
    property bool keyHeld: false
    signal triggered()
    width: 112; height: 140
    activeFocusOnTab: true
    opacity: (enabled ? 1 : Theme.disabledOpacity) * entrance
    scale: (.92 + .08 * entrance) * (holding ? .97 : 1)
    Behavior on scale { enabled: root.entrance === 1; NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
    function begin(): void {
        if (!enabled) return;
        if (!hold) { triggered(); return; }
        wind.stop(); unwind.stop();
        wind.duration = Math.max(1, holdDuration * (1 - progress));
        wind.start();
    }
    function end(): void {
        if (!hold || !wind.running) return;
        wind.stop();
        unwind.start();
    }
    onEnabledChanged: if (!enabled) { wind.stop(); keyHeld = false; progress = 0; }
    NumberAnimation {
        id: wind
        target: root; property: "progress"; to: 1
        easing.type: Easing.InOutQuad
        onFinished: { if (root.progress >= 1) { root.triggered(); root.progress = 0; root.keyHeld = false; } }
    }
    NumberAnimation { id: unwind; target: root; property: "progress"; to: 0; duration: 260; easing.type: Easing.OutCubic }
    onProgressChanged: ring.requestPaint()
    onToneChanged: ring.requestPaint()
    Keys.onPressed: event => {
        if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) && !event.isAutoRepeat) {
            keyHeld = hold; begin(); event.accepted = true;
        }
    }
    Keys.onReleased: event => {
        if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) && !event.isAutoRepeat) {
            keyHeld = false; end(); event.accepted = true;
        }
    }
    Item {
        id: disc
        width: 96; height: 96
        anchors.horizontalCenter: parent.horizontalCenter
        GlassSurface {
            anchors.fill: parent; anchors.margins: 6
            material: "sheet"; radius: width / 2
            // Hover is the neutral wash every control has; the tone shows only once the tile is
            // held or focused from the keyboard.
            color: Qt.tint(Theme.palette.popup, root.holding ? Theme.fade(root.tone, .2)
                : root.activeFocus && root.showFocus ? Theme.fade(root.tone, .12)
                : Theme.fade(Theme.palette.text, pointer.containsMouse ? Theme.hoverAlpha : 0))
            border.color: root.activeFocus && root.showFocus ? Theme.fade(root.tone, .7) : Theme.palette.edge
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
            SymbolIcon {
                anchors.centerIn: parent
                width: 28; height: 28
                name: root.symbol; category: root.category
                filled: root.holding || (root.activeFocus && root.showFocus)
                ink: root.progress > 0 ? root.tone : Theme.palette.text
            }
        }
        Canvas {
            id: ring
            anchors.fill: parent
            renderStrategy: Canvas.Cooperative
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                if (root.progress <= 0) return;
                const c = root.tone;
                ctx.strokeStyle = "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + ",1)";
                ctx.lineWidth = 3; ctx.lineCap = "round";
                ctx.beginPath();
                ctx.arc(width / 2, height / 2, width / 2 - 2, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * root.progress);
                ctx.stroke();
            }
        }
    }
    UiText {
        anchors.top: disc.bottom; anchors.topMargin: 6
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.label; role: "label"
        color: pointer.containsMouse || root.progress > 0 || (root.activeFocus && root.showFocus) ? Theme.palette.text : Theme.palette.muted
    }
    MouseArea {
        id: pointer
        anchors.fill: disc; anchors.margins: 6
        hoverEnabled: true
        cursorShape: root.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onPressed: { root.forceActiveFocus(); if (root.hold) root.begin(); }
        onClicked: if (!root.hold && root.enabled) root.triggered()
        onReleased: root.end()
        onCanceled: root.end()
    }
    Accessible.role: Accessible.Button
    Accessible.name: root.label + (root.hold ? " · hold to confirm" : "")
    Accessible.onPressAction: root.triggered()
}
