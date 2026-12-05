import QtQuick

// A card of rows on a Settings page (SettingsRow, and what opens beneath one): one rounded block,
// the rows parted by hairlines, with an optional title above it and a control beside the title
// (`trailing`, as ↻). `error`: why a change made in it failed, said at its end.
Column {
    id: root
    property string title: ""
    property Component trailing: null
    property string error: ""
    default property alias rows: box.data
    width: parent ? parent.width : 0
    spacing: 8
    Item {
        width: parent.width; height: 22
        visible: root.title.length > 0
        UiText { x: 4; anchors.verticalCenter: parent.verticalCenter; text: root.title; role: "label"; strong: true }
        Loader { anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter; sourceComponent: root.trailing }
    }
    Rectangle {
        width: parent.width; height: box.implicitHeight + (failure.visible ? failure.implicitHeight : 0)
        radius: Theme.cardRadius
        color: Theme.palette.card
        border.width: 1; border.color: Theme.fade(Theme.palette.text, .05)
        Column { id: box; width: parent.width; topPadding: 4; bottomPadding: 4 }
        UiText {
            id: failure
            x: 14; y: box.implicitHeight; width: parent.width - 28; bottomPadding: 10
            visible: root.error.length > 0
            text: root.error; color: Theme.palette.warning; wrapMode: Text.Wrap
        }
    }
}
