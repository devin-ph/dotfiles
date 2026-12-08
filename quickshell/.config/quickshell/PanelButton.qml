import QtQuick

// A square tonal icon button opening a sub-panel. Kept hint-free (GLOSSARY: Hint); `hint`
// feeds Accessible.name for screen readers.
FocusScope {
    id: root
    property string symbol: ""
    property bool on: false
    property color tone: Theme.toneFor(root)
    property string hint: ""
    signal clicked()
    // The sheet's key scope: Escape and Tab reach the sheet from any control in here.
    property Item keyScope: null
    Keys.forwardTo: keyScope ? [keyScope] : []
    implicitWidth: 36; implicitHeight: 36
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: hint
    Accessible.onPressAction: clicked()
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { clicked(); event.accepted = true; }
    }
    Spring { id: press; value: 1; target: 1; epsilon: .0005 }
    scale: press.value
    Rectangle {
        anchors.fill: parent
        radius: Theme.cardRadius
        color: root.on ? Theme.fade(root.tone, pointer.containsMouse ? .22 : Theme.selectedAlpha)
            : pointer.containsMouse ? Theme.palette.cardRaised : Theme.palette.card
        readonly property bool ringed: root.activeFocus && root.focusReason !== Qt.MouseFocusReason
        border.width: ringed ? Theme.focusWidth : 0
        border.color: Theme.palette.focus
        Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
    }
    SymbolIcon {
        anchors.centerIn: parent
        width: Theme.iconSize; height: width
        name: root.symbol; filled: root.on
        ink: root.on ? root.tone : Theme.palette.text
    }
    MouseArea {
        id: pointer
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: press.to(.975, Theme.springs.press)
        onReleased: press.to(1, Theme.springs.press)
        onCanceled: press.to(1, Theme.springs.press)
        onClicked: root.clicked()
    }
}
