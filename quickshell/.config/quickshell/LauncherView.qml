pragma ComponentBehavior: Bound
import QtQuick
import Quickshell

// The launcher's content (Launcher): a search box over the ranked applications. Typing
// filters; Up/Down (or Tab) move the selection, Return launches it, Escape closes. The
// selected row is drawn in the selection role with on-selection text, so it stays readable.
Item {
    id: root
    readonly property int rowHeight: 48
    readonly property int visibleRows: 8
    implicitWidth: 560
    implicitHeight: Theme.inset * 2 + search.implicitHeight + Theme.headerGap + list.height
    // The colours the launcher is drawn with (the probe's surfaces() reports them).
    function colours(): var {
        const row = list.itemAtIndex(Launcher.selected);
        return {glass: String(surface.color), edge: String(surface.border.color),
            selected: row ? row.colours() : null};
    }
    function focusSearch(): void { search.focusInput(); }
    // The pointer selects the row under it only when it really moves (as in PickerView): the
    // list rebuilding or scrolling under a still pointer must not take the selection from the
    // best match or the arrow keys. The first position seen after opening is only recorded, so
    // a pointer resting where the launcher opens selects nothing either.
    property point lastPointer: Qt.point(-1, -1)
    property bool pointerKnown: false
    Connections {
        target: Launcher
        function onVisibleChanged(): void { if (Launcher.visible) root.pointerKnown = false; }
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
        placeholder: "Search applications"
        text: Launcher.query
        onTextChanged: Launcher.query = text
        onNavigated: event => {
            if (event.key === Qt.Key_Escape) Launcher.close();
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) Launcher.launchSelected();
            else if (event.key === Qt.Key_Up || event.key === Qt.Key_Backtab) Launcher.move(-1);
            else if (event.key === Qt.Key_Down || event.key === Qt.Key_Tab) Launcher.move(1);
            else if (event.key === Qt.Key_PageUp) Launcher.move(-root.visibleRows);
            else if (event.key === Qt.Key_PageDown) Launcher.move(root.visibleRows);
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
            width: ListView.view.width
            height: root.rowHeight
            function colours(): var {
                return {background: String(fill.color), text: String(name.color), detail: String(detail.color)};
            }
            Rectangle {
                id: fill
                anchors.fill: parent
                radius: Theme.controlRadius
                color: row.selected ? Theme.roles.selection
                    : hover.hovered ? Theme.fade(Theme.palette.text, Theme.hoverAlpha) : "transparent"
            }
            Image {
                id: icon
                anchors { left: parent.left; leftMargin: Theme.gap + 2; verticalCenter: parent.verticalCenter }
                width: 30; height: 30
                sourceSize: Qt.size(60, 60)
                asynchronous: true
                fillMode: Image.PreserveAspectFit
                source: Quickshell.iconPath(row.modelData.icon || "application-x-executable", "application-x-executable")
            }
            Column {
                anchors { left: icon.right; leftMargin: Theme.headerGap; right: parent.right; rightMargin: Theme.gap
                          verticalCenter: parent.verticalCenter }
                spacing: 1
                UiText {
                    id: name
                    width: parent.width
                    text: row.modelData.name
                    role: "label"; strong: row.selected
                    color: row.selected ? Theme.roles.on_selection : Theme.palette.text
                    elide: Text.ElideRight
                }
                UiText {
                    id: detail
                    width: parent.width
                    visible: text.length > 0
                    text: row.modelData.genericName || row.modelData.comment || ""
                    role: "supporting"
                    color: row.selected ? Theme.roles.on_selection : Theme.palette.muted
                    elide: Text.ElideRight
                }
            }
            HoverHandler {
                id: hover
                onPointChanged: if (hovered) root.pointerAt(row.index, point.scenePosition)
            }
            TapHandler { onTapped: Launcher.launch(row.modelData) }
        }
    }
    UiText {
        anchors.centerIn: list
        visible: list.count === 0
        text: Launcher.apps.length ? "No applications match" : "No applications found"
        role: "supporting"
    }
}
