import QtQuick
import Quickshell
import Quickshell.Wayland

// The power overlay (DESIGN.md §6.5): full-screen layer on the screen whose bar opened it, with
// exclusive keyboard focus while open. Layer namespace q0-power: its rule in hypr/rules.lua blurs
// the whole screen behind it, and a polarity-adaptive radial aperture Shoji veil (calmer behind
// centre typography, gently clearer toward the wallpaper edges) guarantees legibility over any
// wallpaper or window. Clicking outside the switches or pressing Escape closes it.
PanelWindow {
    id: root
    screen: Power.screen || Quickshell.screens[0] || null
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "q0-power"
    WlrLayershell.keyboardFocus: Power.visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    // Mapped while open and while the veil fades out; input passes through once closing.
    visible: Power.visible || veil.opacity > 0
    onVisibleChanged: if (!visible) Power.unmapped()
    mask: Region { width: Power.visible ? root.width : 0; height: Power.visible ? root.height : 0 }
    Connections {
        target: Power
        function onVisibleChanged(): void { if (Power.visible) view.enter(); }
    }
    Component.onCompleted: if (Power.visible) view.enter()

    Item {
        id: veil
        anchors.fill: parent
        opacity: Power.visible ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Power.visible ? Theme.motionPopup : Theme.motionFast
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.curveGlass
            }
        }

        // Polarity-adaptive radial aperture veil: warm paper wash in Light, deep ink haze in Dark.
        Canvas {
            id: aperture
            anchors.fill: parent
            renderStrategy: Canvas.Cooperative
            readonly property color baseColor: Theme.isLight ? Theme.roles.background : Theme.roles.shadow
            readonly property real scrim: Theme.scrimAlpha
            onBaseColorChanged: requestPaint()
            onScrimChanged: requestPaint()
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const cx = width / 2;
                const cy = height * 0.46;
                const r = Math.hypot(width, height) * 0.58;
                const c = baseColor;
                const rgb = Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255);
                const centerA = Math.min(0.72, scrim * 1.25);
                const midA = Math.min(0.62, scrim * 0.98);
                const edgeA = Math.max(0.18, scrim * 0.62);
                const grad = ctx.createRadialGradient(cx, cy, 0, cx, cy, Math.max(1, r));
                grad.addColorStop(0.0, "rgba(" + rgb + "," + centerA + ")");
                grad.addColorStop(0.55, "rgba(" + rgb + "," + midA + ")");
                grad.addColorStop(1.0, "rgba(" + rgb + "," + edgeA + ")");
                ctx.fillStyle = grad;
                ctx.fillRect(0, 0, width, height);
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: Power.close()
        }

        PowerView {
            id: view
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -parent.height * .04
            width: implicitWidth; height: implicitHeight
            focus: true
        }
    }
}
