import QtQuick
import Quickshell
import Quickshell.Wayland

// The power overlay: a full-screen layer on the screen whose bar opened it, with exclusive
// keyboard focus while open. Layer namespace q0-power: its rule in hypr/rules.lua blurs the
// whole screen behind it, and a light veil of the palette background dims it. Clicking
// outside the switches or pressing Escape closes it.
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
    Rectangle {
        id: veil
        anchors.fill: parent
        color: Theme.fade(Theme.roles.background, .38)
        opacity: Power.visible ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Power.visible ? Theme.motionPopup : Theme.motionFast; easing.type: Easing.OutCubic } }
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
