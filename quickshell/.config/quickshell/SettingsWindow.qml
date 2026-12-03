import QtQuick
import Quickshell

// Settings (Settings, SettingsView) as an ordinary window titled "Settings": Hyprland floats it
// in the middle (hypr/rules.lua), and it stays open on its workspace while other windows are used.
// Its glass is the window's own translucent fill, blurred and rounded by Hyprland's decoration.
// Closing it from the compositor closes Settings.
LazyLoader {
    active: Settings.visible
    FloatingWindow {
        title: "Settings"
        color: "transparent"
        implicitWidth: 900
        implicitHeight: 640
        minimumSize: Qt.size(680, 460)
        visible: true
        onVisibleChanged: if (!visible) Settings.close()
        SettingsView { anchors.fill: parent }
    }
}
