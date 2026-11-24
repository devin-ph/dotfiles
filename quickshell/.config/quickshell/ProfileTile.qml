import QtQuick
import QtQuick.Layouts

// A performance profile in the battery sheet's row of three: an icon disc above the profile's
// name on a card, tinted with the sheet's tone while it is the active profile.
ControlButton {
    id: tile
    required property var modelData
    property color tone: Theme.palette.toneBattery
    Layout.fillWidth: true; Layout.preferredWidth: 1
    implicitHeight: 72; padding: 8
    text: modelData.label; symbol: modelData.symbol
    selected: Performance.selected === modelData.key
    enabled: Performance.supported(modelData.key)
    accent: tile.tone
    Accessible.name: "Performance profile · " + modelData.label + (selected ? " · selected" : "")
    onClicked: Performance.setProfile(modelData.key)
    background: Rectangle {
        radius: Theme.cardRadius
        color: tile.selected ? Theme.mix(Theme.palette.card, tile.tone, Theme.selectedAlpha + (tile.down ? .06 : 0))
            : Theme.mix(Theme.palette.card, Theme.palette.text, tile.down ? Theme.pressedAlpha : tile.hovered ? Theme.hoverAlpha : 0)
        border.width: tile.visualFocus ? Theme.focusWidth : tile.selected ? 1 : 0
        border.color: tile.visualFocus ? Theme.palette.focus : Theme.fade(tile.tone, .5)
        Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
        Behavior on border.color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
    }
    contentItem: ColumnLayout {
        spacing: 6
        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 32; Layout.preferredHeight: 32; radius: 10
            color: Theme.fade(tile.selected ? tile.tone : Theme.palette.text, tile.selected ? .18 : .06)
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
            SymbolIcon {
                anchors.centerIn: parent; width: 18; height: 18
                name: tile.symbol; filled: tile.selected
                ink: tile.selected ? tile.tone : Theme.palette.muted
            }
        }
        UiText {
            Layout.fillWidth: true; Layout.minimumWidth: 0; horizontalAlignment: Text.AlignHCenter
            text: tile.text; role: "label"; strong: tile.selected; elide: Text.ElideRight
            color: tile.selected ? Theme.palette.bright : Theme.palette.text
        }
    }
}
