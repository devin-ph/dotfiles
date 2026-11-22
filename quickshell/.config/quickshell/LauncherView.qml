pragma ComponentBehavior: Bound
import QtQuick
import Quickshell

// The launcher's content (Launcher): a search box over the current mode's rows. Typing
// filters; Up/Down (or Tab) move the selection, Return runs it, Escape closes. A mode other than
// apps is named by a chip in the search box, and Backspace in the empty box goes back to apps.
// The selected row is drawn in the selection role with on-selection text, so it stays readable.
Item {
    id: root
    readonly property int rowHeight: 48
    readonly property int visibleRows: 8
    readonly property var chips: ({commands: "Commands", emoji: "Emoji", clipboard: "Clipboard"})
    readonly property var placeholders: ({apps: "Search applications", commands: "Run a command", emoji: "Search emoji",
        clipboard: "Search the clipboard history"})
    // A line of key help under the list, for what is not obvious in each mode.
    readonly property string footer: Launcher.mode === "apps" ? (Launcher.query.length ? "" : "Type > for commands, : for emoji")
        : Launcher.mode === "clipboard" ? "Enter copies · Shift+Delete removes · Backspace returns to apps"
        : Launcher.mode === "emoji" ? "Enter copies the emoji · Backspace returns to apps" : "Backspace returns to apps"
    implicitWidth: 560
    implicitHeight: Theme.inset * 2 + search.implicitHeight + Theme.headerGap + list.height
        + (footer.length ? Theme.gap + help.implicitHeight : 0)
    // The colours the launcher is drawn with (the probe's surfaces() reports them).
    function colours(): var {
        const row = list.itemAtIndex(Launcher.selected);
        return {glass: String(surface.color), edge: String(surface.border.color),
            selected: row ? row.colours() : null};
    }
    function focusSearch(): void { search.focusInput(); sync(); }
    // The box follows the model: a mode switch drops the typed prefix, opening clears it.
    function sync(): void { if (search.text !== Launcher.query) search.text = Launcher.query; }
    // The pointer selects the row under it only when it really moves (as in PickerView): the
    // list rebuilding or scrolling under a still pointer must not take the selection from the
    // best match or the arrow keys. The first position seen after opening is only recorded, so
    // a pointer resting where the launcher opens selects nothing either.
    property point lastPointer: Qt.point(-1, -1)
    property bool pointerKnown: false
    Connections {
        target: Launcher
        function onVisibleChanged(): void { if (Launcher.visible) root.pointerKnown = false; }
        function onQueryChanged(): void { root.sync(); }
        function onModeChanged(): void { root.sync(); }
    }
    function pointerAt(index: int, scene: point): void {
        if (root.pointerKnown && scene.x === root.lastPointer.x && scene.y === root.lastPointer.y) return;
        const moved = root.pointerKnown;
        root.lastPointer = scene;
        root.pointerKnown = true;
        if (moved) Launcher.selected = index;
    }
    GlassSurface { id: surface; anchors.fill: parent; material: "sheet" }
    SearchField {
        id: search
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.inset }
        focus: true
        chip: root.chips[Launcher.mode] || ""
        placeholder: root.placeholders[Launcher.mode] || ""
        onTextChanged: { Launcher.setQuery(text); root.sync(); }
        onNavigated: event => {
            if (event.key === Qt.Key_Escape) Launcher.close();
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) Launcher.activateSelected();
            else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) Launcher.move(-1);
            else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab) Launcher.move(1);
            else if (event.key === Qt.Key_PageUp) Launcher.move(-root.visibleRows);
            else if (event.key === Qt.Key_PageDown) Launcher.move(root.visibleRows);
            else if (event.key === Qt.Key_Backspace) Launcher.setMode("apps");
            else if (event.key === Qt.Key_Delete) Launcher.removeSelected();
        }
    }
    ListView {
        id: list
        anchors { left: parent.left; right: parent.right; top: search.bottom; topMargin: Theme.headerGap
                  leftMargin: Theme.inset; rightMargin: Theme.inset }
        height: Math.max(1, Math.min(root.visibleRows, count)) * root.rowHeight
        clip: true
        model: Launcher.results
        currentIndex: Launcher.selected
        highlightMoveDuration: 0
        boundsBehavior: Flickable.StopAtBounds
        delegate: Item {
            id: row
            required property var modelData
            required property int index
            readonly property bool selected: index === Launcher.selected
            readonly property color ink: selected ? Theme.roles.on_selection : Theme.palette.text
            width: ListView.view.width
            height: root.rowHeight
            function colours(): var {
                return {background: String(fill.color), text: String(name.color), detail: String(detail.color)};
            }
            Component.onCompleted: if (modelData.kind === "clip") Clipboard.request(modelData.item)
            Rectangle {
                id: fill
                anchors.fill: parent
                radius: Theme.controlRadius
                color: row.selected ? Theme.roles.selection
                    : hover.hovered ? Theme.fade(Theme.palette.text, Theme.hoverAlpha) : "transparent"
            }
            // The row's picture: an app's icon, a symbol, an emoji or a clipboard image.
            Item {
                id: icon
                anchors { left: parent.left; leftMargin: Theme.gap + 2; verticalCenter: parent.verticalCenter }
                width: 32; height: 32
                readonly property string symbol: row.modelData.symbol
                    || (row.modelData.kind === "clip" && !row.modelData.item.image ? "local/clipboard-text" : "")
                Image {
                    anchors.centerIn: parent
                    visible: row.modelData.kind === "app"
                    width: 30; height: 30
                    sourceSize: Qt.size(60, 60)
                    asynchronous: true
                    fillMode: Image.PreserveAspectFit
                    source: visible ? Quickshell.iconPath(row.modelData.icon, "application-x-executable") : ""
                }
                SymbolIcon {
                    anchors.centerIn: parent
                    visible: icon.symbol.length > 0
                    width: 20; height: 20
                    name: icon.symbol || "local/circle"
                    ink: row.selected ? Theme.roles.on_selection : Theme.palette.muted
                }
                Text {
                    anchors.centerIn: parent
                    visible: row.modelData.kind === "emoji"
                    text: row.modelData.glyph || ""
                    font.family: "Noto Color Emoji"
                    font.pixelSize: 24
                    textFormat: Text.PlainText
                }
                Rectangle {
                    anchors.fill: parent
                    visible: row.modelData.kind === "clip" && row.modelData.item.image
                    radius: 5
                    color: Theme.palette.cardRaised
                    clip: true
                    Image {
                        anchors.fill: parent
                        sourceSize: Qt.size(64, 64)
                        asynchronous: true
                        fillMode: Image.PreserveAspectCrop
                        source: parent.visible ? Clipboard.thumbs[row.modelData.item.id] || "" : ""
                    }
                }
            }
            Column {
                anchors { left: icon.right; leftMargin: Theme.headerGap; right: remove.visible ? remove.left : parent.right
                          rightMargin: Theme.gap; verticalCenter: parent.verticalCenter }
                spacing: 1
                UiText {
                    id: name
                    width: parent.width
                    text: row.modelData.name
                    role: "label"; strong: row.selected
                    color: row.ink
                    elide: Text.ElideRight
                }
                UiText {
                    id: detail
                    width: parent.width
                    visible: text.length > 0
                    text: row.modelData.detail || ""
                    role: "supporting"
                    color: row.selected ? Theme.roles.on_selection : Theme.palette.muted
                    elide: Text.ElideRight
                }
            }
            HoverHandler {
                id: hover
                onPointChanged: if (hovered) root.pointerAt(row.index, point.scenePosition)
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: Launcher.activate(row.modelData)
            }
            // A clipboard entry's remove button, on the row in use.
            Rectangle {
                id: remove
                visible: row.modelData.kind === "clip" && (row.selected || hover.hovered)
                anchors { right: parent.right; rightMargin: Theme.gap; verticalCenter: parent.verticalCenter }
                width: 28; height: 28; radius: Theme.controlRadius
                color: removeArea.containsMouse ? Theme.fade(row.ink, Theme.hoverAlpha * 1.5) : "transparent"
                SymbolIcon { anchors.centerIn: parent; width: 16; height: 16; name: "local/trash"; ink: row.ink }
                MouseArea {
                    id: removeArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Clipboard.remove(row.modelData.item)
                }
                Accessible.role: Accessible.Button
                Accessible.name: "Remove from the clipboard history"
            }
        }
    }
    UiText {
        anchors.centerIn: list
        visible: list.count === 0
        text: Launcher.mode === "commands" ? "No commands match"
            : Launcher.mode === "emoji" ? Emoji.error || (Emoji.items.length ? "No emoji match" : "Loading emoji…")
            : Launcher.mode === "clipboard" ? Clipboard.error || (!Clipboard.loaded ? ""
                : Clipboard.items.length ? "Nothing in the clipboard history matches" : "The clipboard history is empty")
            : Launcher.apps.length ? "No applications match" : "No applications found"
        role: "supporting"
    }
    UiText {
        id: help
        visible: root.footer.length > 0
        anchors { left: list.left; right: list.right; top: list.bottom; topMargin: Theme.gap; leftMargin: Theme.gap + 2 }
        text: root.footer
        role: "caption"
        elide: Text.ElideRight
    }
}
