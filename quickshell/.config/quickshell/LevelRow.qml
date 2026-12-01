import QtQuick

// A level on the control centre's main page with the square that opens its panel beside it; the
// level is the child (a LevelSlider filling its slot), so every row's bar has one length.
Row {
    id: root
    default property alias level: slot.data
    property alias square: square
    property Item keyScope: null
    spacing: 8
    Item { id: slot; width: root.width - square.width - root.spacing; height: 36 }
    PanelButton { id: square; keyScope: root.keyScope }
}
