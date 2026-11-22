import QtQuick

// A search box on the shared glass (launcher, wallpaper picker, Key guide). It keeps keyboard
// focus; keys it does not use itself (arrows, Return, Escape, Page Up/Down, Backspace in an empty
// box, Shift+Delete) go to `navigated`. A `chip` names what is being searched (a launcher mode).
FocusScope {
    id: root
    property alias text: input.text
    property string placeholder: "Search"
    property string chip: ""
    signal navigated(var event)
    implicitHeight: Theme.controlHeight + 6
    function focusInput(): void { input.forceActiveFocus(); }
    Rectangle {
        anchors.fill: parent
        radius: Theme.controlRadius
        color: Theme.palette.cardRaised
        border.width: 1
        border.color: input.activeFocus ? Theme.palette.focus : Theme.palette.edge
    }
    SymbolIcon {
        id: glyph
        anchors.left: parent.left; anchors.leftMargin: Theme.headerGap
        anchors.verticalCenter: parent.verticalCenter
        name: "system-search"; category: "actions"; ink: Theme.palette.muted
    }
    Rectangle {
        id: chipBox
        visible: root.chip.length > 0
        anchors.left: glyph.right; anchors.leftMargin: Theme.gap
        anchors.verticalCenter: parent.verticalCenter
        width: visible ? chipLabel.implicitWidth + Theme.gap * 2 : 0
        height: chipLabel.implicitHeight + 6
        radius: height / 2
        color: Theme.fade(Theme.palette.primary, Theme.selectedAlpha)
        UiText { id: chipLabel; anchors.centerIn: parent; text: root.chip; role: "label"; color: Theme.palette.text }
    }
    TextInput {
        id: input
        anchors.left: chipBox.visible ? chipBox.right : glyph.right; anchors.leftMargin: Theme.gap + 2
        anchors.right: parent.right; anchors.rightMargin: Theme.headerGap
        anchors.verticalCenter: parent.verticalCenter
        focus: true
        clip: true
        color: Theme.palette.text
        selectionColor: Theme.roles.selection
        selectedTextColor: Theme.roles.on_selection
        font.family: Theme.uiFont
        font.pixelSize: Theme.typeScale.title
        Keys.onPressed: event => {
            const keys = [Qt.Key_Up, Qt.Key_Down, Qt.Key_PageUp, Qt.Key_PageDown, Qt.Key_Return, Qt.Key_Enter,
                          Qt.Key_Escape, Qt.Key_Tab, Qt.Key_Backtab];
            const sideways = (event.key === Qt.Key_Left && input.cursorPosition === 0)
                || (event.key === Qt.Key_Right && input.cursorPosition === input.length);
            const leaving = event.key === Qt.Key_Backspace && input.length === 0;
            const removing = event.key === Qt.Key_Delete && (event.modifiers & Qt.ShiftModifier);
            if (keys.includes(event.key) || sideways || leaving || removing) { root.navigated(event); event.accepted = true; }
        }
        UiText {
            anchors.verticalCenter: parent.verticalCenter
            visible: !input.text.length
            text: root.placeholder
            role: "title"; color: Theme.palette.muted
            font.weight: Font.Normal
        }
    }
}
