import QtQuick

// The Wi-Fi and Bluetooth panels' ↻, before their switch: a look for networks or devices now. Its
// arrow turns while the look runs.
Item {
    id: root
    property bool busy: false
    property string hint: ""
    property Item keyScope: null
    signal clicked()
    implicitWidth: 32; implicitHeight: 32
    activeFocusOnTab: true
    Keys.forwardTo: keyScope ? [keyScope] : []
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { root.clicked(); event.accepted = true; }
    }
    Accessible.role: Accessible.Button
    Accessible.name: hint
    Accessible.onPressAction: root.clicked()
    opacity: enabled ? 1 : Theme.disabledOpacity
    Rectangle {
        anchors.fill: parent; radius: width / 2
        color: Theme.fade(Theme.palette.text, pointer.pressed ? Theme.pressedAlpha : pointer.containsMouse ? Theme.hoverAlpha : 0)
        border.width: root.activeFocus ? Theme.focusWidth : 0
        border.color: Theme.palette.focus
        Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
    }
    SymbolIcon {
        id: arrow
        anchors.centerIn: parent; width: 16; height: 16
        name: "local/arrow-clockwise"
        ink: pointer.containsMouse || root.busy ? Theme.palette.text : Theme.palette.muted
    }
    // Turns while busy; when the look ends it finishes the turn it is in, never snapping back.
    NumberAnimation { id: spin; target: arrow; property: "rotation"; from: 0; to: 360; duration: 900; loops: Animation.Infinite }
    NumberAnimation {
        id: settle; target: arrow; property: "rotation"; to: 360
        duration: Math.max(1, (360 - arrow.rotation) / 360 * 900); easing.type: Easing.OutCubic
        onFinished: arrow.rotation = 0
    }
    onBusyChanged: { if (busy) { settle.stop(); spin.start(); } else if (spin.running) { spin.stop(); settle.start(); } }
    Component.onCompleted: if (busy) spin.start()
    MouseArea {
        id: pointer
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
    Hint { owner: root; requested: pointer.containsMouse; text: root.hint }
}
