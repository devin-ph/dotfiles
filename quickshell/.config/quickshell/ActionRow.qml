import QtQuick
import QtQuick.Layouts

ControlButton {
    id: root
    property string detail: ""
    implicitWidth: Theme.sheetWidth - Theme.inset * 2
    Accessible.name: text + (detail ? " · " + detail : "")
    contentItem: RowLayout {
        spacing: Theme.gap
        SymbolIcon { name: root.symbol; category: root.category; ink: root.ink; visible: root.symbol.length > 0 }
        UiText {
            Layout.fillWidth: true; Layout.minimumWidth: 0
            text: root.text; color: root.ink
            strong: root.selected; elide: Text.ElideRight
        }
        UiText { text: root.detail; role: "supporting"; visible: root.detail.length > 0 }
    }
}
