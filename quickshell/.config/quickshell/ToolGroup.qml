import QtQuick

// A group of related buttons on a soft card (the annotator's header).
Rectangle {
    default property alias buttons: groupRow.data
    width: groupRow.implicitWidth + 6; height: groupRow.implicitHeight + 6
    radius: Theme.controlRadius + 3
    color: Theme.fade(Theme.palette.text, .05)
    border.width: 1
    border.color: Theme.fade(Theme.palette.text, .06)
    Row { id: groupRow; x: 3; y: 3; spacing: 2 }
}
