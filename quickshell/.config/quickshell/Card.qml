import QtQuick
import QtQuick.Layouts

// A grouped block inside a sheet: a soft layer above the glass, with an optional header of a
// tinted icon disc, a title (and subtitle) and a trailing value. Content goes below the header.
Item {
    id: root
    property string symbol: ""
    // An image icon (an application's own) shown instead of the symbol disc.
    property string iconSource: ""
    property string category: "status"
    property string title: ""
    property string subtitle: ""
    property string value: ""
    // The sheet's tone by default; status cards override it.
    property color tone: Theme.toneFor(root)
    property bool filled: false
    property bool raised: false
    property int padding: 12
    // A control at the trailing end of the header (a switch, a button), instead of `value`.
    property Component trailing: null
    default property alias content: body.data
    readonly property bool headed: title.length > 0
    implicitHeight: column.implicitHeight + padding * 2
    Rectangle {
        anchors.fill: parent
        radius: Theme.controlRadius + 3
        color: root.raised ? Theme.palette.cardRaised : Theme.palette.card
        border.width: 1
        border.color: Theme.fade(Theme.palette.text, .05)
    }
    ColumnLayout {
        id: column
        x: root.padding; y: root.padding
        width: root.width - root.padding * 2
        spacing: 10
        RowLayout {
            visible: root.headed
            Layout.fillWidth: true
            spacing: 10
            Image {
                visible: root.iconSource.length > 0
                Layout.preferredWidth: 26; Layout.preferredHeight: 26
                sourceSize.width: 52; sourceSize.height: 52
                source: root.iconSource; asynchronous: true
            }
            Rectangle {
                visible: root.symbol.length > 0 && !root.iconSource.length
                Layout.preferredWidth: 28; Layout.preferredHeight: 28
                radius: 14
                color: Theme.fade(root.tone, .18)
                SymbolIcon { anchors.centerIn: parent; width: 15; height: 15; name: root.symbol; category: root.category; ink: root.tone; filled: root.filled }
            }
            ColumnLayout {
                Layout.fillWidth: true; Layout.minimumWidth: 0
                spacing: 0
                UiText { Layout.fillWidth: true; text: root.title; role: "label"; strong: true; color: Theme.palette.bright; elide: Text.ElideRight }
                UiText { Layout.fillWidth: true; visible: text.length > 0; text: root.subtitle; role: "supporting"; elide: Text.ElideRight }
            }
            UiText { visible: text.length > 0; text: root.value; role: "label"; numeric: true; color: root.tone }
            Loader { active: root.trailing !== null; visible: active; sourceComponent: root.trailing }
        }
        Item {
            id: body
            Layout.fillWidth: true
            implicitHeight: childrenRect.height
            visible: children.length > 0
        }
    }
}
