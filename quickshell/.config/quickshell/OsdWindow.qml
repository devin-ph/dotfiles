import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

// The interactive OSD window: floats at the bottom centre of the focused screen, mapped only
// while the card shows, accepting pointer hover, clicks, drags, and scroll without taking
// keyboard focus. Layer namespace q0-osd (blurred by its rule in hypr/rules.lua).
PanelWindow {
    id: root
    screen: Quickshell.screens.find(s => Hyprland.focusedMonitor && s.name === Hyprland.focusedMonitor.name)
        || Quickshell.screens[0] || null
    anchors.bottom: true
    margins.bottom: 72
    implicitWidth: card.implicitWidth
    implicitHeight: card.implicitHeight
    exclusionMode: ExclusionMode.Ignore
    focusable: false
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "q0-osd"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    // Never over the power overlay.
    visible: (Osd.visible || card.opacity > 0) && !Power.visible
    onVisibleChanged: if (!visible) Osd.setHeld(false)
    OsdCard {
        id: card
        anchors.fill: parent
        opacity: Osd.visible ? 1 : 0
        Behavior on opacity {
            NumberAnimation { duration: Osd.visible ? Theme.motionFast : Theme.motionPopup; easing.type: Easing.OutCubic }
        }
    }
}
