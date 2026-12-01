import QtQuick

// The square beside a level on the control centre's main page: it opens that level's panel and
// shows what the panel is about (a speaker for Output, a microphone for Input; for Display a
// moon, filled and tinted while night light is on). Its hint names the device in use.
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
        color: root.on ? Theme.fade(root.tone, pointer.containsMouse ? .30 : Theme.selectedAlpha)
            : pointer.containsMouse ? Theme.fade(Theme.palette.text, .12) : Theme.palette.card
        readonly property bool ringed: root.activeFocus && root.focusReason !== Qt.MouseFocusReason
        border.width: ringed ? Theme.focusWidth : 1
        border.color: ringed ? Theme.palette.focus : Theme.fade(Theme.palette.text, .05)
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
        onPressed: { root.used = true; press.to(.96, Theme.springs.press); }
        onContainsMouseChanged: if (!containsMouse) root.used = false
        onReleased: press.to(1, Theme.springs.press)
        onCanceled: press.to(1, Theme.springs.press)
        onClicked: root.clicked()
    }
    // Gone once pressed: the page it sits on is about to slide away.
    property bool used: false
    Hint { owner: root; requested: pointer.containsMouse && !root.used; text: root.hint }
}
