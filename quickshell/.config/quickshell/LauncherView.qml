pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Widgets

// Notebook Washi Launcher (DESIGN.md §6.2): an 800 px centred Washi sheet with an unboxed ruled
// SearchField over four cohesive modes:
// - Apps: airy 5-column grid (48 px Colloid icons, Be Vietnam Pro labels, soft watercolor wash
//   selection + Karesansui still-water ink ripple on press).
// - Files ('/'): clean editorial index rows — title ink left, muted directory path right, hairline
//   dividers between rows.
// - Clipboard (Super+V): 3-column borderless paper masonry with quiet tonal separation, hairline
//   dividers, and Maple Mono for code/paths.
// - Emoji (Super+.): crisp 12-column grid headed by italic Lora (Editorial Serif) category titles.
// Zero hover Hint popups anywhere in the launcher.
Item {
    id: root
    readonly property int columns: 5
    readonly property int emojiColumns: 12
    readonly property int tileHeight: 114
    readonly property int fileRowHeight: 46
    readonly property int headerHeight: 32
    readonly property int cardGap: 10
    readonly property var chips: ({apps: "Apps", files: "Files", clipboard: "Clipboard", emoji: "Emoji"})
    readonly property real pageWidth: width - Theme.inset * 2
    readonly property real emojiCell: Math.floor(pageWidth / emojiColumns)
    readonly property real cardWidth: Math.floor((pageWidth - cardGap * 2) / 3)

    // Each page's height: its content up to a limit, or one row for an empty state; files with no
    // query, none.
    function pageHeight(mode: string): real {
        const n = Launcher.results.length;
        if (mode === "apps") return Math.max(1, Math.min(4, Math.ceil(n / columns))) * tileHeight;
        if (mode === "files") return !Launcher.query.trim().length ? 0 : n ? Math.min(9, n) * fileRowHeight : 56;
        if (mode === "emoji") {
            let h = 0;
            for (const row of emojiLayout(Launcher.results)) h += row.header ? headerHeight : emojiCell;
            return Math.max(emojiCell, Math.min(460, h));
        }
        return Math.max(56, Math.min(470, clipLayout(Launcher.results).height));
    }
    readonly property real wantedHeight: pageHeight(Launcher.mode)
    implicitWidth: 800
    // The gap under the search box closes with an empty page.
    implicitHeight: Theme.inset * 2 + search.implicitHeight + Math.max(0, Math.min(Theme.headerGap, body.value)) + body.value
    Spring { id: body }
    onWantedHeightChanged: Launcher.shown && shownMode.length ? body.to(wantedHeight, Theme.springs.glide) : body.jump(wantedHeight)

    readonly property var pages: ({apps: appsPage, files: filesPage, clipboard: clipPage, emoji: emojiPage})
    property string shownMode: ""
    signal entered()
    // Opening shows the mode's page in place; a mode switch pushes from the side it lies on.
    function showPage(): void {
        const next = Launcher.mode;
        if (!Launcher.shown || !shownMode.length || shownMode === next) {
            for (const m of Launcher.modes) if (m !== next) pages[m].visible = false;
            pages[next].show();
            body.jump(wantedHeight);
        } else {
            const direction = Launcher.modes.indexOf(next) > Launcher.modes.indexOf(shownMode) ? 1 : -1;
            pages[shownMode].leave(direction);
            pages[next].arrive(direction);
        }
        shownMode = next;
    }
    function focusSearch(): void { search.focusInput(); sync(); shownMode = ""; showPage(); entered(); }
    // The box follows the model: opening clears it.
    function sync(): void { if (search.text !== Launcher.query) search.text = Launcher.query; }
    // Scroll so a stretch of content shows, on the glide spring instead of a jump; never while the
    // user is scrolling (a flick or the wheel stops the spring too).
    function revealSpan(flick: var, scroller: var, top: real, height: real): void {
        if (flick.moving) return;
        const from = flick.contentY;
        const to = Math.max(0, Math.min(Math.max(0, flick.contentHeight - flick.height),
            top < from ? top : top + height > from + flick.height ? top + height - flick.height : from));
        if (Math.abs(to - from) < .5) return;
        scroller.jump(from);
        scroller.to(to, Theme.springs.glide);
    }
    function reveal(view: var, scroller: var): void {
        if (view.currentIndex < 0 || view.moving) return;
        const from = view.contentY;
        // ListView and GridView share the position modes.
        view.positionViewAtIndex(view.currentIndex, ListView.Contain);
        const to = view.contentY;
        if (Math.abs(to - from) < .5) return;
        view.contentY = from;
        scroller.jump(from);
        scroller.to(to, Theme.springs.glide);
    }
    // The pointer selects the item under it only when it really moves: the list rebuilding or
    // scrolling under a still pointer must not take the selection from the best match or the
    // arrow keys. The first position seen after opening is only recorded.
    property point lastPointer: Qt.point(-1, -1)
    property bool pointerKnown: false
    function pointerAt(index: int, scene: point): void {
        if (root.pointerKnown && scene.x === root.lastPointer.x && scene.y === root.lastPointer.y) return;
        const moved = root.pointerKnown;
        root.lastPointer = scene;
        root.pointerKnown = true;
        if (!moved) return;
        Launcher.selected = index;
    }
    Connections {
        target: Launcher
        function onShownChanged(): void { if (Launcher.shown) root.pointerKnown = false; }
        function onQueryChanged(): void { root.sync(); }
        function onModeChanged(): void { root.sync(); root.showPage(); }
        function onResultsChanged(): void { root.takeResults(); }
    }
    // Only the page of the mode in use takes the results: the mode has changed by the time the
    // new results come, so a page pushed out keeps its own rows instead of drawing the new mode's.
    function takeResults(): void {
        const rows = Launcher.results;
        if (Launcher.mode === "apps") apps.model = rows;
        else if (Launcher.mode === "files") fileList.model = rows;
        else if (Launcher.mode === "clipboard") clips.layout = clipLayout(rows);
        else if (Launcher.mode === "emoji") emojiRows.model = emojiLayout(rows);
    }
    Component.onCompleted: takeResults()

    // ---- Emoji rows: a group's name, then its emoji twelve to a row. Each row carries its items,
    // so a page that is not shown keeps drawing what it had.
    function emojiLayout(results: var): var {
        const rows = [];
        let section = null, row = null;
        results.forEach((item, index) => {
            if (item.kind !== "emoji") return;
            const name = item.section || "";
            if (name !== section) { section = name; row = null; if (name.length) rows.push({header: name}); }
            if (!row || row.items.length === emojiColumns) { row = {header: "", start: index, items: []}; rows.push(row); }
            row.items.push(item);
        });
        return rows;
    }
    function emojiRowOf(rows: var, index: int): int {
        for (let i = rows.length - 1; i >= 0; --i) if (!rows[i].header && rows[i].start <= index) return i;
        return -1;
    }
    // Up and Down keep the column, from row to row across the groups' names.
    function emojiStep(rows: var, steps: int): void {
        let r = emojiRowOf(rows, Launcher.selected);
        if (r < 0) return;
        const col = Launcher.selected - rows[r].start;
        const dir = steps > 0 ? 1 : -1;
        for (let left = Math.abs(steps); left > 0;) {
            let next = r + dir;
            while (next >= 0 && next < rows.length && rows[next].header) next += dir;
            if (next < 0 || next >= rows.length) break;
            r = next;
            left--;
        }
        Launcher.selected = rows[r].start + Math.min(col, rows[r].items.length - 1);
    }

    // ---- Clipboard cards: each goes to the shortest column, so the newest run across the top.
    function clipKind(item: var): string {
        if (item.image) return "image";
        const text = item.text.trim();
        if (/^#(?:[0-9a-f]{3}|[0-9a-f]{6}|[0-9a-f]{8})$/i.test(text) || /^rgba?\(\s*\d+\s*,\s*\d+\s*,\s*\d+/i.test(text)) return "colour";
        if (/^[a-z][a-z0-9+.-]*:\/\/\S+$/i.test(text)) return "url";
        if (/^(?:~|\.{0,2})\/\S*$/.test(text)) return "path";
        if (/[{};]|=>|^\s*(?:function|const|let|import|def|class|return)\b/.test(text)) return "code";
        return "text";
    }
    function clipHeight(row: var): real {
        const kind = clipKind(row.item), inner = cardWidth - 24, chrome = 20 + 22;
        if (kind === "image") return chrome + (cardWidth - 16) * 9 / 16 + 21;
        if (kind === "colour") return chrome + 34;
        const mono = kind === "code" || kind === "path";
        const lines = Math.max(1, Math.min(5, Math.ceil(row.name.length * (mono ? 7.5 : 6.6) / inner)));
        return chrome + lines * (mono ? 19 : 17.5);
    }
    function clipLayout(results: var): var {
        const cols = [[], [], []], heights = [0, 0, 0], where = [];
        results.forEach((row, index) => {
            if (row.kind !== "clip") return;
            const c = heights.indexOf(Math.min(...heights));
            where[index] = [c, cols[c].length];
            cols[c].push({row: row, index: index});
            heights[c] += clipHeight(row) + cardGap;
        });
        return {columns: cols, where: where, height: Math.max(0, Math.max(...heights) - cardGap)};
    }
    function clipCard(c: int, k: int): Item {
        const repeater = [clipCol0, clipCol1, clipCol2][c];
        return repeater ? repeater.itemAt(k) : null;
    }
    // Up and Down within a column; Left and Right to the card beside it in the next column.
    function clipStep(dx: int, dy: int): void {
        const layout = clips.layout, at = layout.where[Launcher.selected];
        if (!at) return;
        let [c, k] = at;
        if (dy) {
            k = Math.max(0, Math.min(layout.columns[c].length - 1, k + dy));
        } else {
            const from = clipCard(c, k), cc = c + dx;
            if (!from || cc < 0 || cc > 2 || !layout.columns[cc].length) return;
            const middle = from.y + from.height / 2;
            let best = 0, gap = Infinity;
            layout.columns[cc].forEach((_, i) => {
                const card = clipCard(cc, i);
                if (card && Math.abs(card.y + card.height / 2 - middle) < gap) { gap = Math.abs(card.y + card.height / 2 - middle); best = i; }
            });
            c = cc; k = best;
        }
        Launcher.selected = layout.columns[c][k].index;
    }

    GlassSurface {
        anchors.fill: parent
        material: "washi"
        radius: Theme.sheetRadius
        shadow: true
    }

    SearchField {
        id: search
        anchors { left: parent.left; right: parent.right; top: parent.top; margins: Theme.inset }
        focus: true
        chip: root.chips[Launcher.mode] || ""
        placeholder: "Search"
        // The files list is one column: Left and Right move in the text.
        sideways: Launcher.mode !== "files"
        onTextChanged: { Launcher.setQuery(text); root.sync(); }
        onNavigated: event => {
            const key = event.key, mode = Launcher.mode;
            const vertical = key === Qt.Key_Up ? -1 : key === Qt.Key_Down ? 1 : key === Qt.Key_PageUp ? -4 : key === Qt.Key_PageDown ? 4 : 0;
            const sideways = key === Qt.Key_Left || key === Qt.Key_Backtab ? -1 : key === Qt.Key_Right || key === Qt.Key_Tab ? 1 : 0;
            if (key === Qt.Key_Escape) Launcher.close();
            else if (key === Qt.Key_Return || key === Qt.Key_Enter) Launcher.activateSelected(!!(event.modifiers & Qt.ShiftModifier));
            else if (key === Qt.Key_Backspace) Launcher.setMode("apps");
            else if (key === Qt.Key_Delete) Launcher.removeSelected();
            else if (mode === "apps") Launcher.move(vertical * root.columns + sideways);
            else if (mode === "files") Launcher.move(vertical || (key === Qt.Key_Tab ? 1 : key === Qt.Key_Backtab ? -1 : 0));
            else if (mode === "emoji") { if (vertical) root.emojiStep(emojiRows.model || [], vertical); else Launcher.move(sideways); }
            else if (vertical) root.clipStep(0, vertical);
            else if (sideways) root.clipStep(sideways, 0);
        }
    }

    // The pages, side by side in time: the one leaving and the one arriving overlap during a push.
    Item {
        id: stage
        anchors { left: parent.left; right: parent.right; top: search.bottom; topMargin: Theme.headerGap
                  leftMargin: Theme.inset; rightMargin: Theme.inset }
        height: body.value
        clip: true

        // ---------------- Apps (5-column Washi grid) ----------------
        SheetPage {
            id: appsPage
            width: parent.width; height: parent.height
            GridView {
                id: apps
                anchors.fill: parent
                clip: true
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds
                cellWidth: Math.floor(width / root.columns)
                cellHeight: root.tileHeight
                highlightFollowsCurrentItem: false
                currentIndex: Launcher.mode === "apps" ? Launcher.selected : -1
                onModelChanged: currentIndex = Qt.binding(() => Launcher.mode === "apps" ? Launcher.selected : -1)
                onCurrentIndexChanged: root.reveal(apps, appsScroll)
                onMovementStarted: appsScroll.stop()
                Spring { id: appsScroll; onValueChanged: if (running) apps.contentY = value }
                delegate: Item {
                    id: tile
                    required property var modelData
                    required property int index
                    readonly property bool current: Launcher.mode === "apps" && Launcher.selected === index
                    property real rise: 0
                    width: apps.cellWidth; height: apps.cellHeight
                    z: current ? 2 : 1

                    // Karesansui still-water ink ripple on press.
                    property point rippleOrigin: Qt.point(0, 0)
                    property real rippleMax: 1
                    function emitRipple(px: real, py: real): void {
                        rippleOrigin = Qt.point(px, py);
                        rippleMax = Math.hypot(Math.max(px, tileBody.width - px), Math.max(py, tileBody.height - py)) + 4;
                        ripple.jump(0);
                        ripple.to(1, Theme.springs.reveal);
                    }
                    Spring { id: ripple; value: 1; target: 1; epsilon: .002 }
                    Spring { id: pressSpring; value: 1; target: 1; epsilon: .0005 }
                    Spring { id: liftSpring; value: 1; target: 1; epsilon: .0005 }
                    onCurrentChanged: liftSpring.to(current ? 1.03 : 1.0, Theme.springs.bloom)
                    Component.onCompleted: liftSpring.jump(current ? 1.03 : 1.0)

                    // Opening: tiles rise in gently one after another.
                    Connections {
                        target: root
                        function onEntered(): void {
                            tile.opacity = 0; tile.rise = 8;
                            comeIn.restart();
                        }
                    }
                    SequentialAnimation {
                        id: comeIn
                        PauseAnimation { duration: Math.min(tile.index, 20) * Theme.motionStagger }
                        ParallelAnimation {
                            NumberAnimation { target: tile; property: "opacity"; to: 1; duration: Theme.motionRow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveRow }
                            NumberAnimation { target: tile; property: "rise"; to: 0; duration: Theme.motionRow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveRow }
                        }
                    }
                    transform: Translate { y: tile.rise }

                    Item {
                        id: tileBody
                        anchors.fill: parent
                        anchors.margins: 4
                        scale: liftSpring.value * pressSpring.value

                        // Soft watercolor selection wash (12-18% mineral primary) + whisper edge.
                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.cardRadius
                            color: tile.current ? Theme.fade(Theme.palette.primary, tileMouse.pressed ? 0.18 : 0.12)
                                : hover.hovered ? Theme.fade(Theme.palette.text, Theme.hoverAlpha)
                                : "transparent"
                            border.width: tile.current ? 1 : 0
                            border.color: Theme.fade(Theme.palette.primary, 0.22)
                            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
                        }

                        // Clipped Karesansui ink ripple.
                        ClippingRectangle {
                            anchors.fill: parent
                            radius: Theme.cardRadius
                            color: "transparent"
                            Rectangle {
                                visible: ripple.value > 0.001 && ripple.value < 0.998
                                x: tile.rippleOrigin.x - width / 2
                                y: tile.rippleOrigin.y - height / 2
                                width: Math.max(0, ripple.value * tile.rippleMax * 2)
                                height: width
                                radius: width / 2
                                color: Theme.fade(Theme.palette.primary, 0.20 * (1 - ripple.value))
                                border.width: 1
                                border.color: Theme.fade(Theme.palette.primary, 0.26 * (1 - ripple.value))
                            }
                        }

                        Column {
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 14
                            width: parent.width - Theme.gap * 2
                            spacing: Theme.tightGap + 2
                            Item {
                                width: 48; height: 48
                                anchors.horizontalCenter: parent.horizontalCenter
                                // Faint warm halo behind the selected app icon.
                                Rectangle {
                                    anchors.centerIn: parent
                                    width: 56; height: 56; radius: 28
                                    color: Theme.fade(Theme.palette.primary, tile.current ? 0.08 : 0)
                                    Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionPopup } }
                                }
                                Image {
                                    id: appIcon
                                    anchors.fill: parent
                                    visible: tile.modelData.kind === "app" || tile.modelData.kind === "action"
                                    sourceSize: Qt.size(96, 96)
                                    asynchronous: true
                                    fillMode: Image.PreserveAspectFit
                                    source: visible ? Quickshell.iconPath(tile.modelData.icon, "application-x-executable") : ""
                                }
                                SymbolIcon {
                                    id: webIcon
                                    anchors.centerIn: parent
                                    visible: tile.modelData.kind === "web"
                                    width: 28; height: 28
                                    name: tile.modelData.symbol || "local/globe"
                                    filled: tile.current
                                    ink: tile.current ? Theme.palette.primary : Theme.palette.muted
                                }
                            }
                            UiText {
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                text: tile.modelData.name
                                role: "body"
                                color: tile.current ? Theme.palette.bright : Theme.palette.text
                                wrapMode: Text.WrapAtWordBoundaryOrAnywhere
                                maximumLineCount: 2
                                elide: Text.ElideRight
                            }
                        }
                    }

                    HoverHandler { id: hover; onPointChanged: if (hovered) root.pointerAt(tile.index, point.scenePosition) }
                    MouseArea {
                        id: tileMouse
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onPressed: mouse => {
                            tile.emitRipple(mouse.x - tileBody.x, mouse.y - tileBody.y);
                            pressSpring.to(.965, Theme.springs.press);
                        }
                        onReleased: pressSpring.to(1, Theme.springs.press)
                        onCanceled: pressSpring.to(1, Theme.springs.press)
                        onClicked: Launcher.activate(tile.modelData)
                    }
                }
            }
            UiText {
                anchors.centerIn: apps
                visible: apps.count === 0
                text: Launcher.apps.length ? "No applications match" : "No applications found"
                role: "supporting"
            }
        }

        // ---------------- Files (Editorial index rows) ----------------
        SheetPage {
            id: filesPage
            width: parent.width; height: parent.height
            ListView {
                id: fileList
                anchors.fill: parent
                clip: true
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds
                highlightFollowsCurrentItem: false
                currentIndex: Launcher.mode === "files" ? Launcher.selected : -1
                onModelChanged: currentIndex = Qt.binding(() => Launcher.mode === "files" ? Launcher.selected : -1)
                onCurrentIndexChanged: root.reveal(fileList, filesScroll)
                onMovementStarted: filesScroll.stop()
                Spring { id: filesScroll; onValueChanged: if (running) fileList.contentY = value }
                delegate: Item {
                    id: fileItem
                    required property var modelData
                    required property int index
                    readonly property bool current: Launcher.mode === "files" && Launcher.selected === index
                    readonly property var file: modelData.kind === "file" ? modelData.item : null
                    width: fileList.width; height: root.fileRowHeight
                    z: 1

                    Rectangle {
                        anchors.fill: parent
                        anchors.topMargin: 2; anchors.bottomMargin: 2
                        radius: Theme.controlRadius
                        color: fileItem.current ? Theme.fade(Theme.palette.primary, 0.13)
                            : fileHover.hovered ? Theme.fade(Theme.palette.text, Theme.hoverAlpha)
                            : "transparent"
                        Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
                    }

                    Item {
                        id: fileIconBox
                        x: Theme.gap
                        anchors.verticalCenter: parent.verticalCenter
                        width: 26; height: 26
                        Image {
                            id: fileIcon
                            anchors.fill: parent
                            sourceSize: Qt.size(52, 52)
                            asynchronous: true
                            fillMode: Image.PreserveAspectFit
                            source: fileItem.file ? Files.icon(fileItem.file) : ""
                        }
                    }

                    // Editorial index row: file name left, muted directory path right.
                    Item {
                        anchors {
                            left: fileIconBox.right; leftMargin: Theme.gap + 2
                            right: parent.right; rightMargin: Theme.gap
                            verticalCenter: parent.verticalCenter
                        }
                        height: parent.height
                        UiText {
                            id: fileName
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            width: Math.min(implicitWidth, parent.width * 0.56)
                            text: fileItem.modelData.name
                            role: "body"
                            strong: fileItem.current
                            color: fileItem.current ? Theme.palette.bright : Theme.palette.text
                            elide: Text.ElideMiddle
                        }
                        UiText {
                            anchors {
                                left: fileName.right; leftMargin: Theme.headerGap
                                right: parent.right
                                verticalCenter: parent.verticalCenter
                            }
                            horizontalAlignment: Text.AlignRight
                            text: fileItem.file ? fileItem.file.folder : ""
                            role: "supporting"
                            face: "mono"
                            elide: Text.ElideLeft
                        }
                    }

                    // Delicate hairline divider between rows.
                    Rectangle {
                        visible: fileItem.index < fileList.count - 1 && !fileItem.current
                        anchors { left: parent.left; right: parent.right; leftMargin: Theme.gap; rightMargin: Theme.gap; bottom: parent.bottom }
                        height: 1
                        color: Theme.palette.divider
                    }

                    HoverHandler { id: fileHover; onPointChanged: if (hovered) root.pointerAt(fileItem.index, point.scenePosition) }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Launcher.activate(fileItem.modelData, false) }
                }
            }
            UiText {
                anchors.centerIn: fileList
                visible: fileList.count === 0 && Launcher.mode === "files" && Launcher.query.trim().length > 0 && Files.loaded
                text: Files.error || "No files match"
                role: "supporting"
            }
        }

        // ---------------- Clipboard (Borderless 3-column paper masonry) ----------------
        SheetPage {
            id: clipPage
            width: parent.width; height: parent.height
            Flickable {
                id: clips
                property var layout: ({columns: [[], [], []], where: [], height: 0})
                anchors.fill: parent
                clip: true
                contentWidth: width
                contentHeight: Math.max(cardsRow.implicitHeight, layout.height)
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds
                onMovementStarted: clipsScroll.stop()
                Spring { id: clipsScroll; onValueChanged: if (running) clips.contentY = value }
                function follow(): void {
                    const at = layout.where[Launcher.selected];
                    const card = at && Launcher.mode === "clipboard" ? root.clipCard(at[0], at[1]) : null;
                    if (card) root.revealSpan(clips, clipsScroll, card.y, card.height);
                }
                Connections { target: Launcher; function onSelectedChanged(): void { Qt.callLater(clips.follow); } }
                Row {
                    id: cardsRow
                    spacing: root.cardGap
                    Repeater {
                        model: 3
                        delegate: Column {
                            id: column
                            required property int index
                            width: root.cardWidth
                            spacing: root.cardGap
                            Repeater {
                                id: cards
                                model: clips.layout.columns[column.index]
                                Component.onCompleted: { if (column.index === 0) root.clipCol0 = cards; else if (column.index === 1) root.clipCol1 = cards; else root.clipCol2 = cards; }
                                // Borderless paper card: soft tonal step, zero heavy box border;
                                // selected gets watercolor primary wash + whisper accent edge.
                                delegate: Rectangle {
                                    id: card
                                    required property var modelData
                                    readonly property var row: modelData.row
                                    readonly property int position: modelData.index
                                    readonly property var item: row.item
                                    readonly property string kind: root.clipKind(item)
                                    readonly property bool current: Launcher.mode === "clipboard" && Launcher.selected === position
                                    readonly property bool mono: kind === "code" || kind === "path"
                                    width: root.cardWidth
                                    height: content.implicitHeight + 20
                                    radius: Theme.cardRadius
                                    color: card.current ? Theme.fade(Theme.palette.primary, 0.14)
                                        : cardHover.hovered ? Theme.fade(Theme.palette.text, Theme.hoverAlpha)
                                        : Theme.fade(Theme.palette.surface, Theme.isLight ? 0.55 : 0.36)
                                    border.width: card.current ? 1 : 0
                                    border.color: Theme.fade(Theme.palette.primary, 0.24)
                                    Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
                                    Component.onCompleted: Clipboard.request(card.item)
                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Launcher.activate(card.row) }
                                    HoverHandler { id: cardHover; onPointChanged: if (hovered) root.pointerAt(card.position, point.scenePosition) }
                                    // Subtle bottom hairline separator for borderless clarity.
                                    Rectangle {
                                        visible: !card.current
                                        anchors { left: parent.left; right: parent.right; leftMargin: 12; rightMargin: 12; bottom: parent.bottom }
                                        height: 1
                                        color: Theme.palette.divider
                                    }
                                    Column {
                                        id: content
                                        x: 12; y: 10
                                        width: parent.width - 24
                                        spacing: 6
                                        // A picture: its thumbnail, then its size.
                                        Rectangle {
                                            visible: card.kind === "image"
                                            x: -4
                                            width: parent.width + 8; height: visible ? width * 9 / 16 : 0
                                            radius: Theme.markRadius
                                            color: Theme.palette.cardRaised
                                            clip: true
                                            Image {
                                                anchors.fill: parent
                                                sourceSize: Qt.size(width * 2, height * 2)
                                                asynchronous: true
                                                fillMode: Image.PreserveAspectCrop
                                                source: parent.visible ? Clipboard.thumbs[card.item.id] || "" : ""
                                            }
                                        }
                                        UiText {
                                            visible: card.kind === "image"
                                            text: card.item.image ? card.item.width + " × " + card.item.height : ""
                                            role: "body"; numeric: true
                                        }
                                        // A colour: its swatch, its value and the other notation.
                                        Row {
                                            visible: card.kind === "colour"
                                            spacing: 10
                                            Rectangle {
                                                width: 34; height: 34
                                                radius: Theme.controlRadius
                                                color: card.kind === "colour" ? root.swatch(card.item.text) : "transparent"
                                            }
                                            Column {
                                                anchors.verticalCenter: parent.verticalCenter
                                                UiText { text: card.kind === "colour" ? card.item.text.trim() : ""; role: "body"; numeric: true }
                                                UiText { text: card.kind === "colour" ? root.otherNotation(card.item.text) : ""; role: "body"; numeric: true; color: Theme.palette.muted }
                                            }
                                        }
                                        // Text, code or a path: up to five lines (Maple Mono for code/paths).
                                        Text {
                                            visible: card.kind !== "image" && card.kind !== "colour"
                                            width: parent.width
                                            text: visible ? card.row.name : ""
                                            textFormat: Text.PlainText
                                            wrapMode: card.mono ? Text.WrapAnywhere : Text.Wrap
                                            maximumLineCount: 5
                                            elide: Text.ElideRight
                                            color: card.current ? Theme.palette.bright : Theme.palette.text
                                            font.family: card.mono ? Theme.monoFont : Theme.uiFont
                                            font.pixelSize: card.mono ? 12 : 13
                                            lineHeight: card.mono ? 1.48 : 1.35
                                        }
                                        // The kind's icon; on the card in use, pin and remove. A pinned card keeps its pin.
                                        Item {
                                            width: parent.width; height: 22
                                            SymbolIcon {
                                                anchors { left: parent.left; verticalCenter: parent.verticalCenter }
                                                width: 14; height: 14
                                                name: "local/" + ({text: "text-t", url: "globe", colour: "eyedropper", code: "app-window", path: "app-window", image: "image"})[card.kind]
                                                ink: card.current ? Theme.palette.primary : Theme.palette.muted
                                            }
                                            Row {
                                                anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                                                spacing: 2
                                                Rectangle {
                                                    width: 22; height: 22
                                                    visible: card.item.pinned || card.current || cardHover.hovered
                                                    radius: Theme.markRadius
                                                    color: pinHover.hovered ? Theme.fade(Theme.palette.text, Theme.hoverAlpha) : "transparent"
                                                    SymbolIcon {
                                                        anchors.centerIn: parent; width: 14; height: 14
                                                        name: "local/push-pin"
                                                        filled: !!card.item.pinned
                                                        ink: !!card.item.pinned ? Theme.palette.primary : Theme.palette.muted
                                                    }
                                                    HoverHandler { id: pinHover }
                                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Clipboard.togglePin(card.item) }
                                                    Accessible.name: card.item.pinned ? "Unpin" : "Pin"
                                                }
                                                Rectangle {
                                                    width: 22; height: 22
                                                    visible: !card.item.pinned && (card.current || cardHover.hovered)
                                                    radius: Theme.markRadius
                                                    color: trashHover.hovered ? Theme.fade(Theme.palette.text, Theme.hoverAlpha) : "transparent"
                                                    SymbolIcon {
                                                        anchors.centerIn: parent; width: 14; height: 14
                                                        name: "local/trash"
                                                        filled: false
                                                        ink: trashHover.hovered ? Theme.palette.critical : Theme.palette.muted
                                                    }
                                                    HoverHandler { id: trashHover }
                                                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: Clipboard.remove(card.item) }
                                                    Accessible.name: "Remove from the clipboard history"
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
                anchors.centerIn: parent
                visible: Launcher.results.length === 0 && Launcher.mode === "clipboard"
                text: Clipboard.error || (!Clipboard.loaded ? ""
                    : Clipboard.items.length ? "Nothing in the clipboard history matches" : "The clipboard history is empty")
                role: "supporting"
            }
        }

        // ---------------- Emoji (Editorial Serif category titles) ----------------
        SheetPage {
            id: emojiPage
            width: parent.width; height: parent.height
            ListView {
                id: emojiRows
                anchors.fill: parent
                clip: true
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds
                highlightFollowsCurrentItem: false
                readonly property int column: currentIndex >= 0 && model && model[currentIndex] ? Launcher.selected - model[currentIndex].start : -1
                currentIndex: Launcher.mode === "emoji" && model ? root.emojiRowOf(model, Launcher.selected) : -1
                onModelChanged: currentIndex = Qt.binding(() => Launcher.mode === "emoji" && model ? root.emojiRowOf(model, Launcher.selected) : -1)
                onCurrentIndexChanged: root.reveal(emojiRows, emojiScroll)
                onMovementStarted: emojiScroll.stop()
                Spring { id: emojiScroll; onValueChanged: if (running) emojiRows.contentY = value }
                delegate: Item {
                    id: erow
                    required property var modelData
                    required property int index
                    width: emojiRows.width
                    height: modelData.header ? root.headerHeight : root.emojiCell
                    z: 1
                    // Italic Editorial Serif (Lora) category header with delicate ink rule.
                    Row {
                        visible: !!erow.modelData.header
                        anchors { left: parent.left; right: parent.right; leftMargin: 4; rightMargin: 4; bottom: parent.bottom; bottomMargin: 5 }
                        spacing: 10
                        UiText {
                            id: categoryTitle
                            text: erow.modelData.header || ""
                            role: "serif"
                            font.pixelSize: 13
                            font.italic: true
                            color: Theme.palette.muted
                        }
                        Rectangle {
                            anchors.verticalCenter: categoryTitle.verticalCenter
                            width: Math.max(0, parent.width - categoryTitle.implicitWidth - 10)
                            height: 1
                            color: Theme.palette.divider
                        }
                    }
                    Repeater {
                        id: cells
                        model: erow.modelData.header ? [] : erow.modelData.items
                        delegate: Item {
                            id: cell
                            required property var modelData
                            required property int index
                            x: index * root.emojiCell
                            width: root.emojiCell; height: root.emojiCell
                            readonly property int position: erow.modelData.start + index
                            readonly property bool current: Launcher.mode === "emoji" && Launcher.selected === position

                            Rectangle {
                                anchors.fill: parent
                                anchors.margins: 3
                                radius: Theme.controlRadius
                                color: cell.current ? Theme.fade(Theme.palette.primary, 0.16)
                                    : cellHover.hovered ? Theme.fade(Theme.palette.text, Theme.hoverAlpha)
                                    : "transparent"
                                Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
                            }
                            Text {
                                id: glyph
                                anchors.centerIn: parent
                                text: cell.modelData.glyph
                                font.family: "Noto Color Emoji"
                                font.pixelSize: 28
                                textFormat: Text.PlainText
                                scale: cell.current ? 1.08 : 1.0
                                Behavior on scale { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveGlass } }
                            }
                            HoverHandler { id: cellHover; onPointChanged: if (hovered) root.pointerAt(cell.position, point.scenePosition) }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { Launcher.selected = cell.position; Launcher.activate(cell.modelData); }
                            }
                        }
                    }
                }
            }
            UiText {
                anchors.centerIn: emojiRows
                visible: emojiRows.count === 0
                text: Emoji.error || (Emoji.items.length ? "No emoji match" : "")
                role: "supporting"
            }
        }
    }

    // The clipboard columns' repeaters, for finding a card by column and place.
    property Item clipCol0: null
    property Item clipCol1: null
    property Item clipCol2: null

    function swatch(text: string): color {
        const t = text.trim(), m = t.match(/^rgba?\(\s*(\d+)\s*,\s*(\d+)\s*,\s*(\d+)/i);
        return m ? Qt.rgba(m[1] / 255, m[2] / 255, m[3] / 255, 1) : Qt.color(t);
    }
    // A hex colour's rgb(), or an rgb() colour's hex.
    function otherNotation(text: string): string {
        const c = swatch(text), t = text.trim();
        const byte = v => Math.round(v * 255);
        if (t.startsWith("#")) return "rgb(" + byte(c.r) + ", " + byte(c.g) + ", " + byte(c.b) + ")";
        return "#" + [c.r, c.g, c.b].map(v => byte(v).toString(16).padStart(2, "0")).join("");
    }
}
