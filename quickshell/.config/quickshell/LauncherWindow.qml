import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

// The launcher window: an overlay on the focused screen with exclusive keyboard focus while
// open. Layer namespace q0-launcher (blurred by its rule in hypr/rules.lua; the transparent
// backdrop stays unblurred, ignore_alpha). A click outside the card closes it.
PanelWindow {
    id: root
    screen: Quickshell.screens.find(s => Hyprland.focusedMonitor && s.name === Hyprland.focusedMonitor.name)
        || Quickshell.screens[0] || null
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "q0-launcher"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    visible: Launcher.visible
    onVisibleChanged: if (visible) { view.opacity = 0; enter.restart(); view.focusSearch(); }
    MouseArea {
        anchors.fill: parent
        onClicked: mouse => { if (!view.contains(mapToItem(view, mouse.x, mouse.y))) Launcher.close(); }
    }
    LauncherView {
        id: view
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height * .22)
        width: implicitWidth; height: implicitHeight
        focus: true
    }
    NumberAnimation { id: enter; target: view; property: "opacity"; from: 0; to: 1; duration: Theme.motionPopup; easing.type: Easing.OutCubic }
}
