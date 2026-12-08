pragma ComponentBehavior: Bound
import QtQuick

// The Key guide's content (KeyGuide): the filter box over the groups of key binds, laid out in
// two columns split where their heights come closest. Each row is what the bind does, then its
// keys as key caps. Typing filters; Up/Down and Page Up/Down scroll when the guide is taller than
// the screen allows; Escape closes, even with text in the box.
Item {
    id: root
    // The most height the window leaves for the card.
    property real availableHeight: 800
    readonly property int columnWidth: 392
    readonly property int columnGap: 40
    readonly property int rowHeight: 30
    readonly property int headerHeight: 30
    // The groups for each column: the split that keeps the taller column shortest, in order.
    readonly property var columns: {
        const groups = KeyGuide.groups;
        const height = group => headerHeight + group.rows.length * rowHeight;
        let best = [groups, []], tallest = Infinity;
        for (let at = 0; at <= groups.length; at++) {
            const left = groups.slice(0, at).reduce((sum, g) => sum + height(g), 0);
            const right = groups.slice(at).reduce((sum, g) => sum + height(g), 0);
            if (Math.max(left, right) < tallest) { tallest = Math.max(left, right); best = [groups.slice(0, at), groups.slice(at)]; }
        }
        return best[0].length ? best : [best[1], []];
    }
    readonly property real bodyHeight: Math.max(rowHeight * 2, Math.min(content.implicitHeight,
        availableHeight - Theme.inset * 2 - search.implicitHeight - Theme.headerGap))
    implicitWidth: Theme.inset * 2 + columnWidth * 2 + columnGap + Theme.gap * 2
    implicitHeight: Theme.inset * 2 + search.implicitHeight + Theme.headerGap + bodyHeight
    function focusSearch(): void { search.focusInput(); if (search.text !== KeyGuide.query) search.text = KeyGuide.query; }
    Connections {
        target: KeyGuide
        function onQueryChanged(): void { if (search.text !== KeyGuide.query) search.text = KeyGuide.query; }
    }
    function scroll(by: real): void {
        body.contentY = Math.max(0, Math.min(body.contentHeight - body.height, body.contentY + by));
    }
    GlassSurface { anchors.fill: parent; material: "washi" }
    SearchField {
        id: search
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.inset }
        focus: true
        placeholder: "Filter key binds"
        onTextChanged: KeyGuide.query = text
        onNavigated: event => {
            if (event.key === Qt.Key_Escape) KeyGuide.close();
            else if (event.key === Qt.Key_Up) root.scroll(-root.rowHeight);
            else if (event.key === Qt.Key_Down) root.scroll(root.rowHeight);
            else if (event.key === Qt.Key_PageUp) root.scroll(-body.height * .8);
            else if (event.key === Qt.Key_PageDown) root.scroll(body.height * .8);
        }
    }
    Flickable {
        id: body
        anchors { left: parent.left; right: parent.right; top: search.bottom; topMargin: Theme.headerGap
                  leftMargin: Theme.inset; rightMargin: Theme.inset }
        height: root.bodyHeight
        clip: true
        contentWidth: width
        contentHeight: content.implicitHeight
        boundsBehavior: Flickable.StopAtBounds
        Row {
            id: content
            x: Theme.gap
            spacing: root.columnGap
            Repeater {
                model: root.columns
                delegate: Column {
                    id: column
                    required property var modelData
                    width: root.columnWidth
                    Repeater {
                        model: column.modelData
                        delegate: Column {
                            id: group
                            required property var modelData
                            width: root.columnWidth
                            Item {
                                width: parent.width; height: root.headerHeight
                                UiText {
                                    anchors { left: parent.left; bottom: parent.bottom; bottomMargin: 7 }
                                    text: group.modelData.name; role: "overline"
                                }
                                Rectangle {
                                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; bottomMargin: 2 }
                                    height: 1
                                    color: Theme.palette.divider
                                }
                            }
                            Repeater {
                                model: group.modelData.rows
                                delegate: Item {
                                    id: row
                                    required property var modelData
                                    width: root.columnWidth; height: root.rowHeight
                                    UiText {
                                        anchors { left: parent.left; right: caps.left; rightMargin: Theme.gap; verticalCenter: parent.verticalCenter }
                                        text: row.modelData.text; role: "body"
                                        elide: Text.ElideRight
                                    }
                                    Row {
                                        id: caps
                                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                        spacing: 3
                                        Repeater {
                                            model: row.modelData.mods.concat(row.modelData.keys)
                                            delegate: KeyCap {}
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    UiText {
        anchors.centerIn: body
        visible: KeyGuide.groups.length === 0
        text: KeyGuide.error || (KeyGuide.rows.length ? "No key binds match" : "")
        role: "supporting"
    }
    // Ceramic/paper key cap: soft tonal fill + whisper ink divider hairline, zero harsh outline.
    component KeyCap: Rectangle {
        id: cap
        required property string modelData
        width: Math.max(height, label.implicitWidth + 12); height: 22
        radius: Theme.markRadius
        color: Theme.palette.cardRaised
        border.width: 1
        border.color: Theme.palette.divider
        UiText { id: label; anchors.centerIn: parent; text: cap.modelData; role: "caption"; color: Theme.palette.text }
    }
}
