import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

// The launcher window (DESIGN.md §6.2): an overlay on the focused screen with exclusive keyboard
// focus while open. Layer namespace q0-launcher (blurred by its rule in hypr/rules.lua; the subtle
// backdrop dim stays below ignore_alpha = 0.2 so only the Washi notebook sheet is blurred).
// Opening, the sheet blooms gently into place on Theme.springs.bloom; closing, it fades and lifts
// 4 px, gives up keyboard focus immediately, and unmaps after.
PanelWindow {
    id: root
    screen: Quickshell.screens.find(s => Hyprland.focusedMonitor && s.name === Hyprland.focusedMonitor.name)
        || Quickshell.screens[0] || null
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "q0-launcher"
    WlrLayershell.keyboardFocus: Launcher.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    visible: Launcher.visible
    onVisibleChanged: if (visible) { view.opacity = 0; drop.jump(-8); appear(); }
    // Also when a key reopens it during its exit: the sheet comes back from where the exit left it.
    function appear(): void {
        exit.stop();
        drop.to(0, Theme.springs.bloom);
        enter.restart();
        view.focusSearch();
    }
    Connections {
        target: Launcher
        function onClosingChanged(): void {
            if (Launcher.closing) { enter.stop(); drop.stop(); exit.restart(); }
            else if (Launcher.visible) root.appear();
        }
    }
    // Gentle translucent screen dim (14-18% — strictly under Hyprland's ignore_alpha = 0.2).
    Rectangle {
        anchors.fill: parent
        color: Theme.fade(Theme.isLight ? Theme.roles.background : Theme.roles.shadow, Theme.isLight ? 0.14 : 0.18)
        opacity: view.opacity
    }
    MouseArea {
        anchors.fill: parent
        onClicked: mouse => { if (!view.contains(mapToItem(view, mouse.x, mouse.y))) Launcher.close(); }
    }
    Spring { id: drop; epsilon: .02 }
    LauncherView {
        id: view
        anchors.horizontalCenter: parent.horizontalCenter
        y: Math.round(parent.height * .20) + drop.value
        width: implicitWidth; height: implicitHeight
        focus: true
    }
    NumberAnimation { id: enter; target: view; property: "opacity"; to: 1; duration: Theme.motionGlassFade; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveGlass }
    ParallelAnimation {
        id: exit
        NumberAnimation { target: view; property: "opacity"; to: 0; duration: Theme.motionClose; easing.type: Easing.InCubic }
        NumberAnimation { target: drop; property: "value"; to: -4; duration: Theme.motionClose; easing.type: Easing.InCubic }
        onFinished: Launcher.closed()
    }
}
