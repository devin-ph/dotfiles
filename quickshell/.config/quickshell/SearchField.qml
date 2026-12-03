import QtQuick

// A search box on the shared glass (launcher, wallpaper picker, Key guide). It keeps keyboard
// focus; keys it does not use itself (arrows, Return, Escape, Page Up/Down, Backspace in an empty
// box, Shift+Delete, and Delete too with `plainDelete`) go to `navigated`. A `chip` names what
// is being searched (a launcher mode).
FocusScope {
    id: root
    property alias text: input.text
    property string placeholder: "Search"
    property string chip: ""
    // Left and Right always go to `navigated` (a grid moves sideways), not only at the text's ends.
    property bool sideways: false
    // Delete without Shift goes to `navigated` too (the wallpaper picker, whose Left and Right never
    // move the cursor, so Delete has nothing to delete).
    property bool plainDelete: false
    signal navigated(var event)
    implicitHeight: Theme.controlHeight + 10
    function focusInput(): void { input.forceActiveFocus(); }
    Rectangle {
        anchors.fill: parent
        radius: Theme.cardRadius
        color: Theme.palette.card
        border.width: 1
        border.color: input.activeFocus ? Theme.fade(Theme.palette.focus, .55) : "transparent"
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
        height: 24
        radius: Theme.markRadius
        color: Theme.fade(Theme.palette.primary, Theme.selectedAlpha)
        UiText { id: chipLabel; anchors.centerIn: parent; text: root.chip; role: "body"; strong: true; color: Theme.palette.highlight }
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
            const sideways = (event.key === Qt.Key_Left && (root.sideways || input.cursorPosition === 0))
                || (event.key === Qt.Key_Right && (root.sideways || input.cursorPosition === input.length));
            const leaving = event.key === Qt.Key_Backspace && input.length === 0;
            const removing = event.key === Qt.Key_Delete && (root.plainDelete || (event.modifiers & Qt.ShiftModifier));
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
