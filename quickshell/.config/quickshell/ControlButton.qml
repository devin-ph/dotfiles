import QtQuick
import QtQuick.Controls

Button {
    id: root
    property string symbol: ""
    property string category: "status"
    property string value: ""
    property string hint: ""
    // Rows for the hint instead of its text (Hint.rows).
    property var hintRows: []
    property bool selected: false
    // Part of a larger control that paints its hover and highlight itself (the control cluster's icons).
    property bool joined: false
    // The island paints the selected tint (its sliding highlight); the button keeps its hover wash.
    property bool islandHighlight: false
    // A circle instead of a rounded square (on a capsule: the capture overlay's toolbar).
    property bool round: false
    property color ink: Theme.palette.text
    // The tint of the selected state (and the ink of a neutral icon while selected).
    property color accent: Theme.toneFor(root)
    property string textRole: "body"
    property bool compact: false
    property int symbolSize: compact ? Theme.barIconSize : Theme.iconSize
    property int contentGap: compact ? 6 : Theme.gap
    property int valueAlignment: compact ? Text.AlignLeft : Text.AlignRight
    property bool emphasized: false
    // Fit painted content inside a stable allocation when optical centering matters.
    property bool fitValue: false
    property int valueWidth: compact ? 32 : Theme.valueWidth
    implicitWidth: symbol.length ? (value.length ? symbolSize + valueWidth + contentGap + padding * 2 : (compact ? Theme.barControlHeight : Theme.controlHeight)) : 90
    implicitHeight: compact ? Theme.barControlHeight : Theme.controlHeight
    padding: compact ? 4 : 6
    hoverEnabled: true
    // Keep pointer activation separate from keyboard navigation focus.
    focusPolicy: Qt.TabFocus
    opacity: enabled ? 1 : Theme.disabledOpacity
    // A bar control sinks a little while pressed.
    Spring { id: press; value: 1; target: 1; epsilon: .0005 }
    scale: press.value
    onPressedChanged: if (compact && !joined) press.to(pressed ? .96 : 1, Theme.springs.press)
    // A neutral icon takes the accent while selected; a status-coloured or grey (off) one keeps its colour.
    readonly property color shownInk: root.selected && Qt.colorEqual(ink, Theme.palette.text) ? accent : ink
    background: Rectangle {
        radius: root.round ? height / 2 : Theme.controlRadius
        color: root.joined || root.selected && root.islandHighlight ? "transparent"
            : root.selected ? Theme.fade(root.accent, Theme.selectedAlpha + (root.down ? .06 : 0))
            : Theme.fade(Theme.palette.text, root.down ? Theme.pressedAlpha : root.hovered ? Theme.hoverAlpha : 0)
        border.width: root.visualFocus ? Theme.focusWidth : 0
        border.color: Theme.palette.focus
        Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
    }
    contentItem: Item {
        Row {
            anchors.centerIn: parent
            spacing: root.symbol.length && (root.value.length || root.text.length) ? root.contentGap : 0
            SymbolIcon {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.symbol.length > 0
                width: root.symbolSize; height: root.symbolSize
                name: root.symbol; category: root.category; ink: root.shownInk
                filled: root.selected
            }
            UiText {
                anchors.verticalCenter: parent.verticalCenter
                width: root.symbol.length ? (root.value.length || root.text.length ? (root.fitValue ? Math.min(root.valueWidth, implicitWidth) : root.valueWidth) : 0) : root.availableWidth
                text: root.value.length ? root.value : root.text
                horizontalAlignment: root.symbol.length ? root.valueAlignment : Text.AlignHCenter
                color: root.shownInk; role: root.textRole
                numeric: root.value.length > 0
                elide: Text.ElideRight; strong: root.emphasized || root.selected
            }
        }
    }
    Hint { owner: root; requested: root.hovered && !root.selected && (root.hint.length > 0 || root.hintRows.length > 0); text: root.hint; rows: root.hintRows }
}
