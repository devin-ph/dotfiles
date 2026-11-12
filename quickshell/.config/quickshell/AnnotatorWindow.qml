import QtQuick
import Quickshell

// The annotator (Annotator, AnnotatorView) as an ordinary window titled "Annotator": Hyprland
// tiles it, floats it (Super+Space), moves it between workspaces and closes it like any other.
// Its glass is the window's own translucent fill, blurred and rounded by Hyprland's decoration.
// A fresh window is made for every open; closing it from the compositor ends the session.
LazyLoader {
    active: Annotator.visible
    FloatingWindow {
        id: window
        title: "Annotator"
        color: "transparent"
        implicitWidth: Math.round((screen ? screen.width : 1920) * .7)
        implicitHeight: Math.round((screen ? screen.height : 1080) * .7)
        minimumSize: Qt.size(760, 460)
        visible: true
        onVisibleChanged: if (!visible) Annotator.hide()
        Component.onCompleted: view.enter()
        AnnotatorView {
            id: view
            anchors.fill: parent
            focus: true
        }
    }
}
