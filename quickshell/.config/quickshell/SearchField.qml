import QtQuick

// Unboxed Ruled Search Field (DESIGN.md §6.2): generous input text resting on a single hairline
// ink rule beneath (1 px divider idle -> 2 px primary focused), with a Phosphor magnifying-glass
// glyph and optional active mode stamp on the left. Keeps keyboard focus; navigation keys go to
// `navigated`. Zero hover Hint popups.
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
    implicitHeight: Theme.controlHeight + 12
    function focusInput(): void { input.forceActiveFocus(); }

    SymbolIcon {
        id: glyph
        anchors.left: parent.left
        anchors.leftMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -2
        width: 18; height: 18
        name: "system-search"; category: "actions"
        ink: input.activeFocus ? Theme.palette.primary : Theme.palette.muted
    }

    // Active mode paper stamp (Apps, Files, Clipboard, Emoji).
    Rectangle {
        id: chipBox
        visible: root.chip.length > 0
        anchors.left: glyph.right; anchors.leftMargin: Theme.gap
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -2
        width: visible ? chipLabel.implicitWidth + 16 : 0
        height: 24
        radius: Theme.markRadius
        color: Theme.fade(Theme.palette.primary, Theme.selectedAlpha)
        UiText {
            id: chipLabel
            anchors.centerIn: parent
            text: root.chip
            role: "caption"; strong: true
            color: Theme.palette.primary
        }
    }

    TextInput {
        id: input
        anchors.left: chipBox.visible ? chipBox.right : glyph.right
        anchors.leftMargin: Theme.gap + 2
        anchors.right: parent.right
        anchors.rightMargin: 4
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -2
        focus: true
        clip: true
        color: Theme.palette.bright
        selectionColor: Theme.roles.selection
        selectedTextColor: Theme.roles.on_selection
        font.family: Theme.uiFont
        font.pixelSize: Theme.typeScale.title + 1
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
            role: "title"
            font.pixelSize: Theme.typeScale.title + 1
            color: Theme.palette.muted
            font.weight: Font.Normal
        }
    }

    // Idle 1 px hairline ink rule across the bottom.
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: Theme.palette.divider
    }

    // Focused 2 px mineral-ink rule blooming smoothly over the hairline.
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: input.activeFocus ? parent.width : 0
        height: 2
        radius: 1
        color: Theme.palette.primary
        opacity: input.activeFocus ? 1 : 0
        Behavior on width { NumberAnimation { duration: Theme.motionPopup; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveGlass } }
        Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
    }
}
