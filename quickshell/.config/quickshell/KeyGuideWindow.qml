import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

// The Key guide window: like the launcher's, an overlay on the focused screen with exclusive
// keyboard focus while open. Layer namespace q0-keyguide (blurred by its rule in hypr/rules.lua;
// the transparent backdrop stays unblurred, ignore_alpha). A click outside the card closes it,
// and so does Super+/ again (hypr/keybinds.lua).
PanelWindow {
    id: root
    screen: Quickshell.screens.find(s => Hyprland.focusedMonitor && s.name === Hyprland.focusedMonitor.name)
        || Quickshell.screens[0] || null
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "q0-keyguide"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    visible: KeyGuide.visible
    onVisibleChanged: if (visible) { view.opacity = 0; enter.restart(); view.focusSearch(); }
    MouseArea {
        anchors.fill: parent
        onClicked: mouse => { if (!view.contains(mapToItem(view, mouse.x, mouse.y))) KeyGuide.close(); }
    }
    KeyGuideView {
        id: view
        anchors.horizontalCenter: parent.horizontalCenter
        // Where the launcher sits, so the top edge stays put while the filter shrinks the card.
        y: Math.round(parent.height * .22)
        availableHeight: parent.height - y - 48
        width: Math.min(implicitWidth, parent.width - 48); height: implicitHeight
        focus: true
    }
    NumberAnimation { id: enter; target: view; property: "opacity"; from: 0; to: 1; duration: Theme.motionPopup; easing.type: Easing.OutCubic }
}
