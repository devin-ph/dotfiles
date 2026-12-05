import QtQuick
import QtQuick.Layouts

// One row in a SettingsCard: an icon, a title (and a line under it), what sits at its end (a
// switch, a value, a button), a hairline above it unless it is the group's first (`divider`).
// - `strength` draws a Wi-Fi network's signal fan in place of `symbol`: 0–1, or 0 for one out of
//   range (the faint fan alone); below 0, none.
// - `clickable`: the pointer tints it, Tab reaches it, Enter or Space works it; `selected` keeps
//   it Selected (a row whose password or Forget is showing). `chevron` for one that opens a page.
// - `faded` for a saved network out of range; `busy` turns an arrow while it connects;
//   confirm() shows a change made from it was saved (a check that fades in and out).
Item {
    id: root
    property string symbol: ""
    property real strength: -1
    property color ink: Theme.palette.text
    property string title: ""
    property color titleColor: Theme.palette.text
    property string subtitle: ""
    property bool faded: false
    property bool clickable: false
    property bool selected: false
    property bool divider: true
    property bool chevron: false
    property bool busy: false
    property int rowHeight: 44
    default property alias trailing: tail.data
    readonly property bool marked: symbol.length > 0 || strength >= 0
    signal clicked()
    function confirm(): void { savedFlash.restart(); }
    width: parent ? parent.width : 0
    height: rowHeight
    activeFocusOnTab: clickable
    Keys.onReturnPressed: clicked()
    Keys.onEnterPressed: clicked()
    Keys.onSpacePressed: clicked()
    Accessible.role: clickable ? Accessible.Button : Accessible.StaticText
    Accessible.name: title + (subtitle ? " · " + subtitle : "")
    Rectangle {
        visible: root.divider
        x: root.marked ? 44 : 14; width: parent.width - x - 14; height: 1
        color: Theme.fade(Theme.palette.text, .06)
    }
    Rectangle {
        anchors.fill: parent; anchors.leftMargin: 4; anchors.rightMargin: 4; anchors.topMargin: 2; anchors.bottomMargin: 2
        radius: Theme.controlRadius
        color: root.selected ? Theme.fade(Theme.toneFor(root), Theme.selectedAlpha) : Theme.fade(Theme.palette.text, hover.hovered && root.clickable ? Theme.hoverAlpha : 0)
        border.width: root.activeFocus ? Theme.focusWidth : 0
        border.color: Theme.palette.focus
        Behavior on color { ColorAnimation { duration: Theme.motionFast } }
    }
    RowLayout {
        anchors.fill: parent; anchors.leftMargin: 14; anchors.rightMargin: 10
        spacing: 12
        SymbolIcon {
            visible: root.symbol.length > 0
            Layout.preferredWidth: 18; Layout.preferredHeight: 18
            name: root.symbol || "local/circle"; ink: root.ink
            opacity: root.faded ? .45 : 1
        }
        WifiSignal {
            visible: root.strength >= 0 && !root.symbol.length
            Layout.preferredWidth: 18; Layout.preferredHeight: 18
            strength: root.strength; ink: root.ink
            opacity: root.faded ? .55 : 1
        }
        ColumnLayout {
            Layout.fillWidth: true; Layout.minimumWidth: 0
            spacing: 1
            UiText { Layout.fillWidth: true; text: root.title; color: root.titleColor; elide: Text.ElideRight; opacity: root.faded ? .45 : 1 }
            UiText { Layout.fillWidth: true; visible: text.length > 0; text: root.subtitle; role: "supporting"; elide: Text.ElideRight }
        }
        SymbolIcon {
            visible: root.busy
            Layout.preferredWidth: 14; Layout.preferredHeight: 14
            name: "local/arrow-clockwise"; ink: Theme.palette.muted
            RotationAnimation on rotation { running: root.busy; from: 0; to: 360; duration: 900; loops: Animation.Infinite }
        }
        Row {
            id: tail
            spacing: 8
            Layout.alignment: Qt.AlignVCenter
            // confirm(): a check fades in before what sits at the end, then out: saved.
            SymbolIcon {
                id: savedMark
                anchors.verticalCenter: parent.verticalCenter
                width: 14; height: 14
                visible: opacity > 0
                opacity: 0
                name: "local/check"; ink: Theme.palette.success
                SequentialAnimation {
                    id: savedFlash
                    NumberAnimation { target: savedMark; property: "opacity"; to: 1; duration: Theme.motionFast; easing.type: Easing.OutCubic }
                    PauseAnimation { duration: 1400 }
                    NumberAnimation { target: savedMark; property: "opacity"; to: 0; duration: Theme.motionGlow; easing.type: Easing.InOutQuad }
                }
            }
        }
        SymbolIcon {
            visible: root.chevron
            Layout.preferredWidth: 12; Layout.preferredHeight: 12
            name: "local/caret-right"; ink: Theme.palette.muted
        }
    }
    HoverHandler { id: hover; cursorShape: root.clickable ? Qt.PointingHandCursor : Qt.ArrowCursor }
    // Takes the click for itself, so a page's click-away handler does not see it.
    TapHandler { enabled: root.clickable; gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: root.clicked() }
}
