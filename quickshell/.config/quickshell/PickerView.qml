pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects

// Floating Gallery Ribbon (DESIGN.md §6.3): a compact Shoji veil tray along the bottom edge.
// - Poetic metadata: 4-5 granulation ink pigment drops + quiet Light/Dark polarity cue (no long
//   filename clutter unless an error occurs).
// - Hidden type-to-filter search: stays invisible while browsing like an exhibition; typing any
//   character or pressing '/' reveals a clean ruled filter bar. First Escape clears & hides the
//   filter; second Escape closes the picker.
// - Elevated focus: the selected thumbnail lifts gently (scale 1.07, y -6 px, soft shadow +
//   subtle active border) while neighbours quiet slightly.
// Zero hover Hint popups.
Item {
    id: root
    readonly property int tileWidth: 168
    readonly property int tileHeight: 95
    readonly property int step: tileWidth + Theme.headerGap
    readonly property var selectedItem: Picker.selected >= 0 ? Picker.results[Picker.selected] : null
    readonly property var selectedSwatches: Picker.swatchesOf(selectedItem, Picker.revision + Picker.paletteRevision)

    // Hidden type-to-filter: revealed when user types or presses '/'.
    property bool searchRevealed: false
    readonly property bool filterVisible: searchRevealed || Picker.query.length > 0
    property real filterHeight: filterVisible ? search.implicitHeight + Theme.gap : 0

    implicitHeight: Theme.headerGap * 2 + filterHeight + metaBar.implicitHeight + Theme.gap + strip.height
    Behavior on filterHeight { NumberAnimation { duration: Theme.motionPopup; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveGlass } }

    function fileUrl(path: string): string { return "file://" + path.split("/").map(encodeURIComponent).join("/"); }
    function focusSearch(): void { search.focusInput(); }
    function resetFilter(): void { searchRevealed = false; Picker.query = ""; }

    // The selection in the strip's middle: on Theme.springs.glide when moving, at once on rebuild.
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
            slide.to(to, Theme.springs.glide);
        }
    }
    function recentre(): void { rebuilt = true; Qt.callLater(centre); }

    Connections {
        target: Picker
        function onResultsChanged(): void { root.recentre(); }
        function onSelectedChanged(): void { Qt.callLater(root.centre); }
        function onShownChanged(): void { if (!Picker.shown) root.searchRevealed = false; }
    }

    GlassSurface {
        anchors.fill: parent
        material: "veil"
        radius: Theme.sheetRadius
        shadow: true
    }

    // Collapsible hidden type-to-filter ruled SearchField (keeps focus even at height 0).
    Item {
        id: filterWrap
        anchors {
            left: parent.left; right: parent.right; top: parent.top
            leftMargin: Theme.inset; rightMargin: Theme.inset
            topMargin: root.filterVisible ? Theme.headerGap : 0
        }
        height: root.filterHeight
        opacity: root.filterVisible ? 1 : 0
        clip: true
        Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }

        SearchField {
            id: search
            anchors { left: parent.left; right: parent.right; top: parent.top }
            focus: true
            sideways: true
            plainDelete: true
            placeholder: "Filter wallpapers"
            text: Picker.query
            onTextChanged: {
                if (text === "/" && !root.searchRevealed && !Picker.query.length) {
                    root.searchRevealed = true;
                    text = "";
                    return;
                }
                if (text.length > 0) root.searchRevealed = true;
                Picker.query = text;
            }
            onNavigated: event => {
                if (event.key === Qt.Key_Escape) {
                    if (root.filterVisible) root.resetFilter();
                    else Picker.close();
                } else if (event.key === Qt.Key_Delete) {
                    if (root.selectedItem && !event.isAutoRepeat) Picker.trash(root.selectedItem.path);
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                    if (root.selectedItem) Picker.pick(root.selectedItem.path);
                    Picker.close();
                } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab) {
                    Picker.move(-1);
                } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab) {
                    Picker.move(1);
                } else if (event.key === Qt.Key_PageUp) {
                    Picker.move(-8);
                } else if (event.key === Qt.Key_PageDown) {
                    Picker.move(8);
                }
            }
        }
    }

    // Poetic metadata row: 4-5 granulation ink pigment drops + quiet Light/Dark cue + subtle counter.
    Item {
        id: metaBar
        anchors {
            left: parent.left; right: parent.right
            top: filterWrap.bottom
            topMargin: root.filterVisible ? 0 : Theme.headerGap
            leftMargin: Theme.inset; rightMargin: Theme.inset
        }
        implicitHeight: 24
        height: implicitHeight

        Row {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: 12

            // Granulation ink pigment drops (4-5 circular mineral swatches).
            Row {
                anchors.verticalCenter: parent.verticalCenter
                visible: root.selectedSwatches.length > 0
                spacing: 6
                Repeater {
                    model: root.selectedSwatches
                    delegate: Rectangle {
                        required property string modelData
                        width: 12; height: 12; radius: 6
                        color: modelData
                        border.width: 1
                        border.color: Theme.fade(Theme.palette.text, Theme.isLight ? 0.18 : 0.24)
                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 1
                            radius: width / 2
                            color: "transparent"
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.16)
                        }
                    }
                }
            }
        }

        // Right side: trash error if any, otherwise quiet gallery index.
        UiText {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, parent.width * 0.45)
            horizontalAlignment: Text.AlignRight
            text: Picker.trashError.length ? Picker.trashError
                : Picker.results.length ? (Picker.selected + 1) + " / " + Picker.results.length : ""
            color: Picker.trashError.length ? Theme.palette.critical : Theme.palette.muted
            role: "supporting"
            numeric: !Picker.trashError.length
            elide: Text.ElideRight
        }
    }

    // Rounded organic mask for thumbnails (Theme.cardRadius = 12).
    Rectangle { id: tileMask; width: root.tileWidth; height: root.tileHeight; radius: Theme.cardRadius; visible: false; layer.enabled: true }

    Item {
        id: strip
        anchors {
            left: parent.left; right: parent.right; bottom: parent.bottom
            leftMargin: Theme.headerGap; rightMargin: Theme.headerGap; bottomMargin: Theme.headerGap
        }
        // Extra vertical headroom so the selected thumbnail elevates smoothly (y -6 px, scale 1.07).
        height: root.tileHeight + 24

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
            spacing: Theme.headerGap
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
                z: selected ? 2 : 1

                Spring { id: lift; value: 0; target: 0; epsilon: .002 }
                Component.onCompleted: lift.jump(selected ? 1 : 0)
                onSelectedChanged: lift.to(selected ? 1 : 0, Theme.springs.bloom)

                Item {
                    id: frameWrap
                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: 2 - 6 * lift.value
                    width: root.tileWidth; height: root.tileHeight
                    scale: 1.0 + 0.07 * lift.value
                    opacity: 0.78 + 0.22 * lift.value

                    // Soft ambient elevation shadow behind focused thumbnail.
                    RectangularShadow {
                        anchors.fill: frame
                        visible: lift.value > 0.02
                        opacity: lift.value
                        radius: Theme.cardRadius
                        offset.y: 6
                        blur: 18
                        spread: -2
                        color: Theme.palette.shadow
                    }

                    Rectangle {
                        id: frame
                        anchors.fill: parent
                        radius: Theme.cardRadius
                        color: Theme.fade(Theme.palette.text, .06)

                        Image {
                            anchors.fill: parent
                            asynchronous: true
                            fillMode: Image.PreserveAspectCrop
                            sourceSize: Qt.size(root.tileWidth * 2, root.tileHeight * 2)
                            source: Picker.isReady(tile.modelData, Picker.revision) ? root.fileUrl(tile.modelData.thumbnail) : ""
                            opacity: status === Image.Ready ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: Theme.motionPopup } }
                            layer.enabled: true
                            layer.effect: MultiEffect { maskEnabled: true; maskSource: tileMask; maskThresholdMin: .5; maskSpreadAtMin: 1 }
                        }

                        // Soft active border (organic, never a harsh 2 px white box).
                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.cardRadius
                            color: "transparent"
                            border.width: tile.selected ? 1.5 : 1
                            border.color: tile.selected ? Theme.fade(Theme.palette.primary, 0.85)
                                : Theme.fade(Theme.palette.text, 0.12)
                        }

                        // Active desktop wallpaper indicator dot in bottom-left.
                        Rectangle {
                            visible: tile.desktop
                            anchors { left: parent.left; bottom: parent.bottom; margins: 6 }
                            width: 12; height: 12; radius: 6
                            color: Qt.rgba(0, 0, 0, 0.45)
                            Rectangle {
                                anchors.centerIn: parent
                                width: 7; height: 7; radius: 3.5
                                color: Theme.palette.primary
                            }
                        }
                    }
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
