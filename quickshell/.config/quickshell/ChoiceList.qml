pragma ComponentBehavior: Bound
import QtQuick

// One choice among a few (the output in use, a card's profile, a port): a row each, by its
// icon and name; the chosen one on the selection fill, its icon in the tone, with a dot.
// items: [{key, label, icon}] · current: the chosen key.
Column {
    id: list
    property var items: []
    property var current: null
    property color tone: Theme.toneFor(list)
    property var forward: []
    signal chosen(var key)
    width: parent ? parent.width : 0
    spacing: 2
    Repeater {
        model: list.items
        delegate: Item {
            id: choice
            required property var modelData
            readonly property bool current: modelData.key === list.current
            width: list.width; height: 32
            activeFocusOnTab: true
            Keys.forwardTo: list.forward
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { list.chosen(choice.modelData.key); event.accepted = true; }
            }
            Accessible.role: Accessible.RadioButton
            Accessible.checked: current
            Accessible.name: modelData.label
            Rectangle {
                anchors.fill: parent; radius: Theme.controlRadius
                color: choice.current ? Theme.fade(Theme.palette.selectionFill, .24 + (pointer.containsMouse ? .08 : 0))
                    : Theme.fade(Theme.palette.text, pointer.containsMouse ? Theme.hoverAlpha : 0)
                border.width: choice.activeFocus ? Theme.focusWidth : 0
                border.color: Theme.palette.focus
                Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
            }
            SymbolIcon {
                x: 10; anchors.verticalCenter: parent.verticalCenter
                width: 15; height: 15
                visible: !!choice.modelData.icon
                name: choice.modelData.icon || ""
                ink: choice.current ? list.tone : Theme.palette.muted
            }
            UiText {
                x: choice.modelData.icon ? 35 : 12; anchors.verticalCenter: parent.verticalCenter
                width: parent.width - x - 26
                text: choice.modelData.label; elide: Text.ElideRight
                strong: choice.current
                color: choice.current ? Theme.palette.bright : Theme.palette.muted
            }
            Rectangle {
                visible: choice.current
                x: parent.width - 18; anchors.verticalCenter: parent.verticalCenter
                width: 6; height: 6; radius: 3
                color: list.tone
            }
            MouseArea {
                id: pointer
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: list.chosen(choice.modelData.key)
            }
        }
    }
}
