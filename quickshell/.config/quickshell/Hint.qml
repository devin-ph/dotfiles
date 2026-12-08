import QtQuick
import QtQuick.Layouts
import Quickshell

// A passive glass label under a control: a line or two of text, or rows of a name and a value.
PopupWindow {
    id: root
    required property Item owner
    property string text: ""
    // Instead of text: [{label, value, muted}], the values aligned in a column; a muted one is grey.
    property var rows: []
    property bool requested: false
    property bool ready: false
    // Held back after a sheet closes until the pointer leaves the control: a hint mapped as the
    // sheet unmaps is drawn by Hyprland with the closing sheet's last frame, squashed to its size.
    property bool suppressed: false
    // A control inside a sheet (PopupSheet's content) shows its hint while the sheet is open; the
    // bar's and every other wait until no sheet is open.
    readonly property bool inSheet: {
        for (let item = owner; item; item = item.parent) if (item.objectName === "q0-sheet") return true;
        return false;
    }
    readonly property bool permitted: requested && !suppressed && (text.length > 0 || rows.length > 0) && (inSheet || Theme.visibleSheets === 0)
    visible: permitted && ready
    onRequestedChanged: if (!requested) suppressed = false
    Connections {
        target: Theme
        function onVisibleSheetsChanged(): void { if (root.requested && Theme.visibleSheets === 0) root.suppressed = true; }
    }
    anchor.item: owner
    anchor.rect.x: owner.width / 2
    anchor.rect.y: owner.height + Theme.gap
    anchor.edges: Edges.Top | Edges.Left
    anchor.gravity: Edges.Bottom
    grabFocus: false
    mask: Region {} // Hints never receive pointer input or take a grab.
    color: "transparent"
    readonly property Item content: rows.length ? table : label
    implicitWidth: content.width + 22
    implicitHeight: content.implicitHeight + 14
    onPermittedChanged: {
        ready = false;
        if (permitted) showDelay.restart();
        else showDelay.stop();
    }
    onVisibleChanged: if (visible) { body.opacity = 0; body.y = -3; reveal.restart(); }
    Timer { id: showDelay; interval: Theme.hintDelay; onTriggered: root.ready = true }
    ParallelAnimation {
        id: reveal
        NumberAnimation { target: body; property: "opacity"; to: 1; duration: Theme.motionPopup; easing.type: Easing.OutCubic }
        NumberAnimation { target: body; property: "y"; to: 0; duration: Theme.motionPopup; easing.type: Easing.OutCubic }
    }
    Item {
        id: body
        width: root.width; height: root.height
        GlassSurface { anchors.fill: parent; material: "hint" }
        UiText {
            id: label
            visible: !root.rows.length
            x: 11; y: 7
            width: Math.min(340, Math.ceil(implicitWidth) + 4)
            text: root.text
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
        }
        GridLayout {
            id: table
            visible: root.rows.length > 0
            x: 11; y: 7
            width: implicitWidth
            columns: 2; columnSpacing: 18; rowSpacing: 3
            Repeater {
                model: root.rows.reduce((cells, row) => cells.concat([{text: row.label}, {text: row.value, value: true, muted: !!row.muted}]), [])
                UiText {
                    required property var modelData
                    Layout.alignment: modelData.value ? Qt.AlignRight : Qt.AlignLeft
                    Layout.maximumWidth: modelData.value ? -1 : 240
                    text: modelData.text; numeric: !!modelData.value; elide: Text.ElideRight
                    color: !modelData.value ? Theme.palette.text : modelData.muted ? Theme.palette.muted : Theme.palette.bright
                }
            }
        }
    }
}
