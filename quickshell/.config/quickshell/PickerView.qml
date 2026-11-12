pragma ComponentBehavior: Bound
import QtQuick
import "Palette.js" as Palette

// The wallpaper picker's content (Picker): a search box, the thumbnail grid and, beside it,
// the palette the selected wallpaper would produce. The pointer or the arrow keys select a
// wallpaper (its preview follows); a click or Return applies it; Escape closes. The picker
// stays open after a pick, so the desktop's change can be watched and another one tried.
Item {
    id: root
    readonly property int columns: Math.max(3, Math.floor(grid.width / 210))
    readonly property real cellWidth: Math.floor(grid.width / columns)
    readonly property real cellHeight: Math.round((cellWidth - Theme.gap) * 9 / 16) + Theme.gap
    readonly property var selectedItem: Picker.selected >= 0 ? Picker.shown[Picker.selected] || null : null
    readonly property var preview: selectedItem ? Picker.previewOf(selectedItem.path, Picker.previewRevision) : null
    readonly property var previewed: preview && preview.state === "ready" ? Palette.presentation(preview.colors) : null
    implicitWidth: 1180
    implicitHeight: 740
    function fileUrl(path: string): string { return "file://" + path.split("/").map(encodeURIComponent).join("/"); }
    function focusSearch(): void { search.focusInput(); }
    // The colours the picker is drawn with (the probe's surfaces() reports them).
    function colours(): var {
        return {glass: String(surface.color), edge: String(surface.border.color),
            swatches: swatches.children.length};
    }
    // Keep the selection in view (it moves with the keys, a new filter or a new listing).
    function reveal(): void { if (Picker.selected >= 0) grid.positionViewAtIndex(Picker.selected, GridView.Contain); }
    Connections {
        target: Picker
        function onSelectedChanged(): void { Qt.callLater(root.reveal); }
        function onShownChanged(): void { Qt.callLater(root.reveal); }
    }
    GlassSurface { id: surface; anchors.fill: parent; material: "sheet" }
    SearchField {
        id: search
        anchors { left: parent.left; top: parent.top; margins: Theme.inset }
        width: grid.width
        focus: true
        placeholder: "Search wallpapers"
        text: Picker.query
        onTextChanged: Picker.query = text
        onNavigated: event => {
            const page = root.columns * Math.max(1, Math.floor(grid.height / root.cellHeight));
            const at = Picker.selected;
            if (event.key === Qt.Key_Escape) Picker.close();
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { if (root.selectedItem) Picker.pick(root.selectedItem.path); }
            else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab) Picker.select(at - 1);
            else if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab) Picker.select(at + 1);
            else if (event.key === Qt.Key_Up) Picker.select(at - root.columns);
            else if (event.key === Qt.Key_Down) Picker.select(at + root.columns);
            else if (event.key === Qt.Key_PageUp) Picker.select(at - page);
            else if (event.key === Qt.Key_PageDown) Picker.select(at + page);
        }
    }
    GridView {
        id: grid
        anchors { left: parent.left; top: search.bottom; bottom: footer.top
                  leftMargin: Theme.inset; topMargin: Theme.headerGap; bottomMargin: Theme.gap }
        width: parent.width - side.width - Theme.inset * 3
        clip: true
        model: Picker.shown
        cellWidth: root.cellWidth
        cellHeight: root.cellHeight
        cacheBuffer: Math.max(0, Math.round(root.cellHeight * 4))
        boundsBehavior: Flickable.StopAtBounds
        keyNavigationEnabled: false
        delegate: Item {
            id: cell
            required property var modelData
            required property int index
            readonly property bool selected: index === Picker.selected
            readonly property bool applied: modelData.path === Picker.current
            width: root.cellWidth
            height: root.cellHeight
            Rectangle {
                id: frame
                anchors.fill: parent
                anchors.margins: Theme.gap / 2
                radius: Theme.controlRadius
                color: Theme.fade(Theme.palette.text, .05)
                clip: true
                Image {
                    anchors.fill: parent
                    anchors.margins: 1
                    asynchronous: true
                    cache: true
                    fillMode: Image.PreserveAspectCrop
                    sourceSize: Qt.size(320, 180)
                    source: Picker.isReady(cell.modelData.path, Picker.readyRevision) ? root.fileUrl(cell.modelData.thumbnail) : ""
                    opacity: status === Image.Ready ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: Theme.motionPopup } }
                }
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: "transparent"
                    border.width: cell.selected ? 2 : 1
                    border.color: cell.selected ? Theme.roles.border_active : Theme.palette.edge
                }
                Rectangle {
                    visible: cell.applied
                    anchors { right: parent.right; top: parent.top; margins: 6 }
                    width: badge.implicitWidth + 12; height: badge.implicitHeight + 4
                    radius: height / 2
                    color: Theme.roles.selection
                    UiText { id: badge; anchors.centerIn: parent; text: "Current"; role: "caption"; color: Theme.roles.on_selection }
                }
            }
            TapHandler { onTapped: { Picker.select(cell.index); Picker.pick(cell.modelData.path); } }
        }
        // The pointer selects the wallpaper under it when it moves, not when the grid scrolls
        // under a still pointer (that would fight the arrow keys).
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.NoButton
            hoverEnabled: true
            property point last: Qt.point(-1, -1)
            onPositionChanged: mouse => {
                const scene = mapToItem(null, mouse.x, mouse.y);
                if (scene.x === last.x && scene.y === last.y) return;
                last = scene;
                const index = grid.indexAt(mouse.x + grid.contentX, mouse.y + grid.contentY);
                if (index >= 0 && index !== Picker.selected) Picker.select(index);
            }
        }
        UiText {
            anchors.centerIn: parent
            visible: grid.count === 0
            text: Picker.loading ? "Loading wallpapers…" : Picker.error || "No wallpapers match"
            role: "supporting"
        }
    }
    Item {
        id: footer
        anchors { left: grid.left; right: grid.right; bottom: parent.bottom; bottomMargin: Theme.inset }
        height: Theme.controlHeight - 8
        UiText {
            anchors.verticalCenter: parent.verticalCenter
            role: "supporting"
            text: Picker.shown.length + (Picker.query.length ? " of " + Picker.items.length : "") + " wallpapers"
                + (Picker.generating ? " · making thumbnails " + Picker.readyCount + "/" + Picker.items.length : "")
        }
        UiText {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            role: "supporting"
            text: Picker.applying.length ? "Applying " + Picker.applying.split("/").pop() + "…"
                : ""
        }
    }
    Column {
        id: side
        anchors { right: parent.right; top: parent.top; margins: Theme.inset }
        width: 300
        spacing: Theme.headerGap
        Rectangle {
            width: parent.width; height: Math.round(width * 9 / 16)
            radius: Theme.controlRadius
            color: Theme.fade(Theme.palette.text, .05)
            clip: true
            Image {
                anchors.fill: parent
                asynchronous: true
                fillMode: Image.PreserveAspectCrop
                sourceSize: Qt.size(320, 180)
                source: root.selectedItem && Picker.isReady(root.selectedItem.path, Picker.readyRevision)
                    ? root.fileUrl(root.selectedItem.thumbnail) : ""
            }
            // The bar as this wallpaper's palette would draw it.
            Rectangle {
                visible: root.previewed !== null
                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 8 }
                height: 24; radius: 6
                color: root.previewed ? root.previewed.bar : "transparent"
                border.width: 1
                border.color: root.previewed ? root.previewed.edge : "transparent"
                Row {
                    anchors { left: parent.left; leftMargin: 8; verticalCenter: parent.verticalCenter }
                    spacing: 6
                    Repeater {
                        model: 4
                        delegate: Rectangle {
                            required property int index
                            width: index === 0 ? 14 : 6; height: 6; radius: 3
                            color: !root.previewed ? "transparent" : index === 0 ? root.previewed.primary : root.previewed.muted
                        }
                    }
                }
                UiText {
                    anchors.centerIn: parent
                    text: "12:00"; role: "caption"; numeric: true
                    color: root.previewed ? root.previewed.text : "transparent"
                }
            }
        }
        // The side's heading: what the swatches are, and whose they are.
        Column {
            width: parent.width
            spacing: 2
            UiText { width: parent.width; text: "Palette"; role: "value"; strong: true }
            UiText {
                width: parent.width
                text: root.selectedItem ? root.selectedItem.name : ""
                role: "supporting"
                elide: Text.ElideMiddle
            }
        }
        UiText {
            width: parent.width
            visible: root.preview !== null && root.preview.state === "error"
            role: "supporting"
            text: visible ? "No preview: " + root.preview.error : ""
            wrapMode: Text.Wrap
        }
        Grid {
            id: swatches
            columns: 5
            spacing: Theme.gap
            Repeater {
                model: ["background", "surface", "surface_alt", "foreground", "foreground_muted",
                        "accent", "accent_alt", "border_active", "selection", "on_selection",
                        "success", "warning", "error", "info", "shadow"]
                delegate: Rectangle {
                    id: swatch
                    required property string modelData
                    width: Math.floor((side.width - Theme.gap * 4) / 5); height: 44
                    radius: Theme.controlRadius
                    color: root.preview && root.preview.state === "ready" ? root.preview.colors.roles[modelData]
                        : Theme.fade(Theme.palette.text, .05)
                    border.width: 1
                    border.color: Theme.palette.edge
                }
            }
        }
        // Text on the previewed surfaces, as the desktop would show it.
        Rectangle {
            width: parent.width; height: 64
            radius: Theme.controlRadius
            visible: root.previewed !== null
            color: root.previewed ? root.previewed.popup : "transparent"
            border.width: 1
            border.color: root.previewed ? root.previewed.edge : "transparent"
            Column {
                anchors { left: parent.left; leftMargin: Theme.headerGap; verticalCenter: parent.verticalCenter }
                spacing: 3
                UiText { text: "Notification title"; role: "label"; strong: true; color: root.previewed ? root.previewed.text : "transparent" }
                UiText { text: "Body text on a sheet"; role: "supporting"; color: root.previewed ? root.previewed.muted : "transparent" }
            }
            Rectangle {
                anchors { right: parent.right; rightMargin: Theme.headerGap; verticalCenter: parent.verticalCenter }
                width: selectionLabel.implicitWidth + 16; height: 24; radius: Theme.controlRadius
                color: root.preview && root.preview.state === "ready" ? root.preview.colors.roles.selection : "transparent"
                UiText {
                    id: selectionLabel
                    anchors.centerIn: parent; text: "Selected"; role: "caption"
                    color: root.preview && root.preview.state === "ready" ? root.preview.colors.roles.on_selection : "transparent"
                }
            }
        }
    }
}
