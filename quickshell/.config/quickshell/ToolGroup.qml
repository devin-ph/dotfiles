import QtQuick

// A borderless tonal group of related buttons (the annotator's header).
Rectangle {
    default property alias buttons: groupRow.data
    width: groupRow.implicitWidth + 6; height: groupRow.implicitHeight + 6
    radius: Theme.cardRadius
    color: Theme.palette.card
    Row { id: groupRow; x: 3; y: 3; spacing: 2 }
}
