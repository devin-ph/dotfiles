import QtQuick
import QtQuick.Layouts

// A connection tile (Wi-Fi, Bluetooth): filled with the solid accent while its radio is on.
// Clicking the tile shows its list; the power glyph in its corner switches the radio.
FocusScope {
    id: root
    property string symbol: ""
    property string category: "status"
    property string title: ""
    property string detail: ""
    property bool on: false
    property bool selected: false
    property bool available: true
    signal chosen()
    signal toggled()
    readonly property string switchName: (on ? "Turn off " : "Turn on ") + title
    implicitHeight: 64
    activeFocusOnTab: true
    opacity: available ? 1 : Theme.disabledOpacity
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { chosen(); event.accepted = true; }
        else if (event.key === Qt.Key_Space && available) { toggled(); event.accepted = true; }
    }
    Rectangle {
        id: face
        anchors.fill: parent
        radius: Theme.cardRadius
        color: Theme.palette.card
        border.width: root.activeFocus ? Theme.focusWidth : root.selected ? 1.5 : 1
        border.color: root.activeFocus ? Theme.palette.focus : root.selected ? Theme.fade(root.on ? Theme.palette.bright : Theme.toneFor(root), .7) : Theme.fade(Theme.palette.text, .05)
        Rectangle {
            anchors.fill: parent; radius: parent.radius
            opacity: root.on ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.motionPopup; easing.type: Easing.OutCubic } }
            color: Theme.toneFor(root)
        }
        Rectangle {
            anchors.fill: parent; radius: parent.radius
            color: Theme.fade(root.on ? Theme.palette.onAccent : Theme.palette.text, tile.containsMouse ? Theme.hoverAlpha : 0)
        }
    }
    MouseArea {
        id: tile
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.chosen()
    }
    RowLayout {
        anchors.fill: parent; anchors.leftMargin: 12; anchors.rightMargin: 8
        spacing: 10
        SymbolIcon {
            Layout.preferredWidth: 18; Layout.preferredHeight: 18
            name: root.symbol; category: root.category; filled: root.on
            ink: root.on ? Theme.palette.onAccent : Theme.palette.muted
        }
        ColumnLayout {
            Layout.fillWidth: true; Layout.minimumWidth: 0
            spacing: 1
            UiText { Layout.fillWidth: true; text: root.title; role: "label"; strong: true; elide: Text.ElideRight
                color: root.on ? Theme.palette.onAccent : Theme.palette.bright }
            UiText { Layout.fillWidth: true; text: root.detail; role: "supporting"; elide: Text.ElideRight
                color: root.on ? Theme.fade(Theme.palette.onAccent, .75) : Theme.palette.muted }
        }
        Rectangle {
            id: radio
            Layout.preferredWidth: 28; Layout.preferredHeight: 28; radius: 14
            Accessible.role: Accessible.Button
            Accessible.name: root.switchName
            color: power.containsMouse ? Theme.fade(root.on ? Theme.palette.onAccent : Theme.palette.text, Theme.hoverAlpha) : "transparent"
            SymbolIcon {
                anchors.centerIn: parent; width: 14; height: 14
                name: "system-shutdown"; category: "actions"
                ink: root.on ? Theme.palette.onAccent : Theme.palette.muted
            }
            MouseArea {
                id: power
                anchors.fill: parent
                hoverEnabled: true
                enabled: root.available
                cursorShape: Qt.PointingHandCursor
                onClicked: root.toggled()
            }
            Hint { owner: radio; requested: power.containsMouse && root.available; text: root.switchName }
        }
    }
}
