import QtQuick

// One tactile Shoji/ceramic switch of the power overlay (DESIGN.md §6.5). A `hold` tile runs
// only after it has been held for `holdDuration` (pointer, Enter or Space): a fine mineral ink
// ring fills around it, and letting go early winds the ring back smoothly. Zero hover Hints.
FocusScope {
    id: root
    property string symbol: ""
    property string category: "actions"
    property string label: ""
    property bool hold: true
    property bool showFocus: false
    property color tone: Theme.palette.primary
    property int holdDuration: 800
    property real progress: 0
    property real entrance: 1
    readonly property bool holding: pointer.pressed || keyHeld
    property bool keyHeld: false
    signal triggered()
    width: 112; height: 142
    activeFocusOnTab: true
    opacity: (enabled ? 1 : Theme.disabledOpacity) * entrance

    Spring { id: pressSpring; value: 1; target: 1; epsilon: .0005 }
    onHoldingChanged: { pressSpring.to(holding ? .965 : 1, Theme.springs.press); ring.requestPaint(); }
    scale: (.92 + .08 * entrance) * pressSpring.value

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
    NumberAnimation { id: unwind; target: root; property: "progress"; to: 0; duration: 240; easing.type: Easing.OutCubic }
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
            material: "veil"
            radius: width / 2
            shadow: true
            opticalRim: true
            color: Qt.tint(Theme.palette.veil, root.holding ? Theme.fade(root.tone, .20)
                : root.activeFocus && root.showFocus ? Theme.fade(root.tone, .14)
                : Theme.fade(Theme.palette.text, pointer.containsMouse ? Theme.hoverAlpha : 0))
            border.color: root.holding ? Theme.fade(root.tone, .55)
                : root.activeFocus && root.showFocus ? Theme.fade(root.tone, .65)
                : Theme.palette.edge
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
            SymbolIcon {
                anchors.centerIn: parent
                width: 28; height: 28
                name: root.symbol; category: root.category
                filled: root.holding || (root.activeFocus && root.showFocus)
                ink: root.progress > 0 || (root.activeFocus && root.showFocus) ? root.tone : Theme.palette.text
            }
        }

        // Fine hold-to-confirm mineral ink ring.
        Canvas {
            id: ring
            anchors.fill: parent
            renderStrategy: Canvas.Cooperative
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                if (root.progress <= 0) return;
                const cx = width / 2, cy = height / 2, r = width / 2 - 2;
                const track = Theme.palette.text;
                ctx.strokeStyle = "rgba(" + Math.round(track.r * 255) + "," + Math.round(track.g * 255) + "," + Math.round(track.b * 255) + ",0.12)";
                ctx.lineWidth = 2.5;
                ctx.beginPath();
                ctx.arc(cx, cy, r, 0, Math.PI * 2);
                ctx.stroke();

                const c = root.tone;
                ctx.strokeStyle = "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + ",0.96)";
                ctx.lineWidth = 2.5;
                ctx.lineCap = "round";
                ctx.beginPath();
                ctx.arc(cx, cy, r, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * root.progress);
                ctx.stroke();
            }
        }
    }

    UiText {
        anchors.top: disc.bottom; anchors.topMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
        text: root.label; role: "label"
        color: pointer.containsMouse || root.progress > 0 || (root.activeFocus && root.showFocus) ? Theme.palette.bright : Theme.palette.muted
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
