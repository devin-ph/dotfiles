import QtQuick
import QtQuick.Controls

// A one-line text field on a raised card (a Wi-Fi password, a DNS server, an address). `mono` for
// addresses; `invalid` rims it in the warning colour until it is typed in again. Its rim brightens
// under the pointer and takes the focus colour while typed in; reached with Tab, its text is
// selected, ready to be typed over.
TextField {
    id: field
    property bool mono: false
    property bool invalid: false
    implicitHeight: Theme.controlHeight
    leftPadding: 12; rightPadding: 12
    placeholderTextColor: Theme.palette.muted
    selectByMouse: true
    font.family: mono ? Theme.monoFont : Theme.uiFont; font.pixelSize: Theme.typeScale.body
    color: Theme.palette.text
    selectionColor: Theme.palette.selectionFill; selectedTextColor: Theme.palette.onSelection
    onTextEdited: invalid = false
    onActiveFocusChanged: if (activeFocus && (focusReason === Qt.TabFocusReason || focusReason === Qt.BacktabFocusReason)) selectAll()
    background: Rectangle {
        radius: Theme.controlRadius
        color: Theme.palette.cardRaised
        border.width: field.invalid || field.activeFocus ? Theme.focusWidth : 1
        border.color: field.invalid ? Theme.palette.warning : field.activeFocus ? Theme.palette.focus
            : field.hovered ? Theme.fade(Theme.palette.text, .3) : Theme.palette.edge
        Behavior on border.color { ColorAnimation { duration: Theme.motionFast } }
    }
}
