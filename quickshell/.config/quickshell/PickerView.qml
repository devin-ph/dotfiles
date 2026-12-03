pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects

// The wallpaper picker's filmstrip (Picker), on glass along the bottom of the screen: the search
// box, the selected wallpaper's name and colours, and the strip of thumbnails, newest first. The
// strip keeps the selection in its middle, sliding on the move spring. The arrow keys and the
// wheel move the selection one wallpaper at a time (Page Up/Down eight); a click selects, a click
// on the selection applies it and leaves the picker open to try another, Return applies it and
// closes, Delete moves it to the Trash (the desktop's own after a dialog, PickerWindow), Escape
// closes. The selected wallpaper is outlined; the desktop's carries a dot.
Item {
    id: root
    readonly property int tileWidth: 176
    readonly property int tileHeight: 99
    readonly property int step: tileWidth + Theme.gap
    // Room around a tile for the selection's outline (2 px, 2 px off the tile).
    readonly property int ring: 4
    readonly property var selectedItem: Picker.selected >= 0 ? Picker.results[Picker.selected] : null
    implicitHeight: Theme.headerGap * 2 + search.height + Theme.gap + strip.height
    function fileUrl(path: string): string { return "file://" + path.split("/").map(encodeURIComponent).join("/"); }
    function focusSearch(): void { search.focusInput(); }
    // The selection in the strip's middle: on the move spring when it moves, at once when the
    // strip was rebuilt (a filter, a new listing, opening).
    property bool rebuilt: true
    function centre(): void {
        if (Picker.selected < 0 || film.width <= 0) return;
        const to = Picker.selected * step + tileWidth / 2 - film.width / 2;
        if (rebuilt || !Picker.shown) {
            rebuilt = false;
            slide.jump(to);
            film.contentX = to;
        } else {
            if (!slide.running) slide.jump(film.contentX);
            slide.to(to, Theme.springs.move);
        }
    }
    function recentre(): void { rebuilt = true; Qt.callLater(centre); }
    Connections {
        target: Picker
        function onResultsChanged(): void { root.recentre(); }
        function onSelectedChanged(): void { Qt.callLater(root.centre); }
    }
    GlassSurface { anchors.fill: parent; material: "sheet" }
    SearchField {
        id: search
        anchors { left: parent.left; top: parent.top; margins: Theme.headerGap }
        width: 280; height: Theme.controlHeight + 2
        focus: true
        sideways: true
        plainDelete: true
        placeholder: "Search"
        text: Picker.query
        onTextChanged: Picker.query = text
        onNavigated: event => {
            if (event.key === Qt.Key_Escape) Picker.close();
            else if (event.key === Qt.Key_Delete) { if (root.selectedItem && !event.isAutoRepeat) Picker.trash(root.selectedItem.path); }
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { if (root.selectedItem) Picker.pick(root.selectedItem.path); Picker.close(); }
            else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab) Picker.move(-1);
            else if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab) Picker.move(1);
            else if (event.key === Qt.Key_PageUp) Picker.move(-8);
            else if (event.key === Qt.Key_PageDown) Picker.move(8);
        }
    }
    // The selected wallpaper: its name, then its colours as shares of one bar.
    Row {
        anchors { right: parent.right; rightMargin: Theme.headerGap; verticalCenter: search.verticalCenter }
        spacing: Theme.headerGap
        UiText {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 380)
            text: Picker.trashError.length ? Picker.trashError : root.selectedItem ? root.selectedItem.name : ""
            color: Picker.trashError.length ? Theme.palette.critical : Theme.palette.text
            role: "body"
            elide: Text.ElideRight
        }
        Row {
            id: swatches
            readonly property var colours: Picker.coloursOf(root.selectedItem, Picker.revision)
            readonly property real room: 150 - spacing * Math.max(0, colours.length - 1)
            anchors.verticalCenter: parent.verticalCenter
            visible: colours.length > 0
            spacing: 2
            Repeater {
                model: swatches.colours
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property int radiusEnd: Theme.markRadius - 1
                    width: swatches.room * modelData[1]; height: 10
                    color: modelData[0]
                    topLeftRadius: index === 0 ? radiusEnd : 0
                    bottomLeftRadius: topLeftRadius
                    topRightRadius: index === swatches.colours.length - 1 ? radiusEnd : 0
                    bottomRightRadius: topRightRadius
                }
            }
        }
    }
    // Every thumbnail is cut to the tile's rounded shape with this.
    Rectangle { id: tileMask; width: root.tileWidth; height: root.tileHeight; radius: Theme.controlRadius; visible: false; layer.enabled: true }
    Item {
        id: strip
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom
                  leftMargin: Theme.headerGap; rightMargin: Theme.headerGap; bottomMargin: Theme.headerGap }
        height: root.tileHeight + root.ring * 2 + 2
        // A wheel notch (or a touchpad's worth of one) moves the selection one wallpaper.
        WheelHandler {
            property real sum: 0
            target: null
            onWheel: event => {
                const delta = -(event.angleDelta.y || event.angleDelta.x);
                if (Math.sign(delta) !== Math.sign(sum)) sum = 0;
                sum += delta;
                while (Math.abs(sum) >= 120) {
                    const way = Math.sign(sum);
                    Picker.move(way);
                    sum -= way * 120;
                }
            }
        }
        UiText {
            anchors.centerIn: parent
            visible: film.count === 0 && !(Picker.loading && !Picker.items.length)
            text: Picker.items.length ? "No wallpapers match" : Picker.error
            role: "supporting"
        }
        ListView {
            id: film
            anchors.fill: parent
            orientation: ListView.Horizontal
            spacing: Theme.gap
            // The first and the last wallpaper can sit in the middle too.
            leftMargin: width / 2 - root.tileWidth / 2
            rightMargin: leftMargin
            clip: true
            interactive: false
            cacheBuffer: root.step * 6
            model: Picker.results
            onWidthChanged: root.recentre()
            Spring { id: slide; onValueChanged: if (running) film.contentX = value }
            delegate: Item {
                id: tile
                required property var modelData
                required property int index
                readonly property bool selected: index === Picker.selected
                readonly property bool desktop: modelData.path === Picker.current
                width: root.tileWidth; height: film.height
                Rectangle {
                    id: frame
                    anchors.centerIn: parent
                    width: root.tileWidth; height: root.tileHeight
                    radius: Theme.controlRadius
                    color: Theme.fade(Theme.palette.text, .05)
                    Image {
                        anchors.fill: parent
                        asynchronous: true
                        fillMode: Image.PreserveAspectCrop
                        sourceSize: Qt.size(root.tileWidth, root.tileHeight)
                        source: Picker.isReady(tile.modelData, Picker.revision) ? root.fileUrl(tile.modelData.thumbnail) : ""
                        opacity: status === Image.Ready ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: Theme.motionPopup } }
                        layer.enabled: true
                        layer.effect: MultiEffect { maskEnabled: true; maskSource: tileMask; maskThresholdMin: .5; maskSpreadAtMin: 1 }
                    }
                    // The wallpaper the desktop shows.
                    Rectangle {
                        visible: tile.desktop
                        anchors { left: parent.left; bottom: parent.bottom; margins: 4 }
                        width: 12; height: 12; radius: 6
                        color: Qt.rgba(0, 0, 0, .45)
                        Rectangle { anchors.centerIn: parent; width: 8; height: 8; radius: 4; color: Theme.palette.primary }
                    }
                }
                Rectangle {
                    visible: tile.selected
                    anchors { fill: frame; margins: -root.ring }
                    radius: Theme.controlRadius + root.ring
                    color: "transparent"
                    border.width: 2
                    border.color: Theme.palette.text
                }
                TapHandler {
                    onTapped: {
                        if (tile.selected) Picker.pick(tile.modelData.path);
                        else Picker.select(tile.index);
                    }
                }
            }
        }
    }
}
