pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

// Notification popups (Notifications.popups, newest on top) at the top right of the focused
// screen, below the bar. Layer namespace q0-notifications (blurred by its rule in
// hypr/rules.lua, whose ignore_alpha leaves the transparent width unblurred; Capture
// waits for them to fade before it freezes the screen). Mapped only while a popup shows: never during do not
// disturb (except critical), an inhibitor or the power overlay. A sheet open over their corner
// (the control centre included) pushes them to its left; they slide back when it closes, and a
// click on them closes it (its focus grab). Hovering pauses the timeouts. Only the cards take input.
PanelWindow {
    id: root
    screen: Quickshell.screens.find(s => Hyprland.focusedMonitor && s.name === Hyprland.focusedMonitor.name)
        || Quickshell.screens[0] || null
    // The full width, so the stack slides inside the window rather than resizing the layer.
    anchors { top: true; left: true; right: true }
    // Normal exclusion: placed below the bar's exclusive zone.
    margins { top: Theme.gap; left: 10; right: 10 }
    readonly property int stackWidth: 360
    // The stack's right edge: the window's, or just left of a sheet that would cover the stack.
    readonly property real stackRight: {
        // From the screen, not the window: an unmapped window may not have its width yet.
        const right = screen ? screen.width - margins.left - margins.right : stackWidth;
        const left = right - stackWidth;
        let edge = right;
        for (const area of Notifications.sheetAreas) {
            if (!screen || area.screen !== screen.name) continue;
            const x = area.x - margins.left;
            if (x < right && x + area.width > left) edge = Math.min(edge, x - Theme.gap);
        }
        return edge;
    }
    implicitHeight: Math.max(1, stack.implicitHeight)
    exclusionMode: ExclusionMode.Normal
    focusable: false
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "q0-notifications"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region { item: stack }
    visible: Notifications.popupsShown
    onVisibleChanged: if (!visible) Notifications.hovered = false
    Column {
        id: stack
        readonly property real targetX: root.stackRight - width
        Spring { id: slideX; epsilon: .2 }
        onTargetXChanged: if (root.visible) slideX.to(targetX, Theme.springs.glide); else slideX.jump(targetX)
        Connections {
            target: root
            function onVisibleChanged(): void { if (root.visible) slideX.jump(stack.targetX); }
        }
        Component.onCompleted: slideX.jump(targetX)
        x: slideX.value
        width: root.stackWidth
        HoverHandler { onHoveredChanged: Notifications.hovered = hovered && root.visible }
        spacing: Theme.gap
        Repeater {
            model: Notifications.popups
            delegate: NotificationCard {
                id: popup
                required property int nid
                width: stack.width
                notification: Notifications.find(nid)
                popup: true
                opacity: 0
                Component.onCompleted: enter.start()
                NumberAnimation { id: enter; target: popup; property: "opacity"; to: 1; duration: Theme.motionPopup; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveGlass }
            }
        }
    }
}
