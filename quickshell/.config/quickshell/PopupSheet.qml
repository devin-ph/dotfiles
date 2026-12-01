pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Window
import Quickshell
import Quickshell.Hyprland

PopupWindow {
    id: root
    required property PanelWindow panel
    property string title: ""
    // A muted line beside the title (e.g. "40%" or the selected date).
    property string subtitle: ""
    // Without a heading (the control centre): no title, the body at the top.
    property bool headed: true
    // On a page that leads back (a control centre panel), Escape goes back instead of closing.
    // No sheet has a close button: Escape, a click outside or its bar control close it.
    property bool canGoBack: false
    signal backRequested()
    // Where along its top edge the sheet grows from as it opens: the control that opened it.
    property real originX: width / 2
    // The sheet's own colour, which its controls take (Theme.toneFor).
    property color tone: Theme.palette.primary
    property Component sheetBody
    // Drawn across the whole glass, under the content (the media sheet's blurred artwork).
    property Component backdrop: null
    // Controls at the end of the heading (the notification centre's Clear all).
    property Component headerActions: null
    property bool acquiredFocus: false
    // Set while Hyprland ends the grab itself (a click outside the sheet), which hands the
    // keyboard to whatever was clicked.
    property bool clearedByCompositor: false
    property bool hintsRegistered: false
    // Closing plays out before the sheet unmaps; `shown` is the sheet as the user sees it.
    property bool closing: false
    readonly property bool shown: visible && !closing
    readonly property Item keyScope: content
    property Item keyTarget: content
    readonly property bool hasKeyboardFocus: content.activeFocus
    readonly property bool grabActive: grab.active
    signal opened()
    signal navigationKey(var event)
    anchor.window: panel
    // The window starts at the bar and leaves the gap above the glass clear, so the sheet can
    // drop into place from just under the bar.
    anchor.rect.y: panel.height
    mask: Region { item: surface }
    visible: false
    grabFocus: false
    color: "transparent"
    // Every sheet is one width. Nothing is drawn outside the glass: Hyprland blurs a popup's whole
    // rectangle, so a drop shadow would show as a blurred halo.
    implicitWidth: Theme.sheetWidth
    readonly property real bodyHeight: body.item ? (body.item as Item).implicitHeight : 0
    // A body whose height animates (the control centre's panels) asks for a steadier window
    // height, its reserveHeight: the window is not resized on every frame, only the glass.
    readonly property real bodyReserve: body.item && (body.item as Item).reserveHeight !== undefined ? (body.item as Item).reserveHeight : bodyHeight
    readonly property real glassHeight: headed ? Math.ceil((Theme.inset * 2 + Theme.controlHeight + Theme.headerGap + bodyHeight) / 4) * 4 : Math.ceil(Theme.inset * 2 + bodyHeight)
    readonly property real openHeight: Theme.gap + (headed ? glassHeight : Math.ceil(Theme.inset * 2 + bodyReserve))
    // The height while hidden is the last open one: the body unloads as the sheet closes, and a
    // shrink before the unmap squashes the last frame into the header strip as Hyprland fades it out.
    property real heldHeight: 0
    onOpenHeightChanged: if (visible) heldHeight = openHeight
    implicitHeight: visible ? openHeight : heldHeight
    function present(): void {
        if (closing) { exit.stop(); closing = false; visible = false; }
        visible = true;
    }
    function dismiss(): void {
        if (!visible || closing) return;
        closing = true;
        enter.stop(); grow.stop(); drop.stop();
        exit.restart();
    }
    function toggle(): void { if (shown) dismiss(); else present(); }
    function enterSheet(): void {
        exit.stop();
        surface.opacity = 0;
        grow.jump(.92); drop.jump(-8);
        grow.to(1, Theme.springs.sheet); drop.to(0, Theme.springs.sheet);
        enter.restart();
        enterRows();
    }
    // The rows arrive in sequence: each rises 6 px and fades in, 25 ms after the one above. A
    // body's top-level items are its rows, so they must not bind their own opacity.
    property var rowRuns: []
    property Item rowsFor: null
    function enterRows(): void {
        stopRows();
        const item = body.item as Item;
        rowsFor = item;
        if (!item) return;
        // A body may name its rows; otherwise they are its top-level items.
        const own = (item as Item).rows !== undefined ? (item as Item).rows : Array.from(item.children);
        const rows = (headed ? [heading] : []).concat(own.filter(r => r.visible && r.height > 0));
        rows.forEach((row, i) => {
            // Rows carry no transform of their own; the one there is this sheet's rise from before.
            let shift = row.transform.length === 1 ? row.transform[0] : null;
            if (!shift) { shift = rise.createObject(row); row.transform = [shift]; }
            row.opacity = 0; shift.y = 6;
            const run = rowEnter.createObject(root, {row: row, shift: shift, delay: Theme.motionRowDelay + i * Theme.motionStagger});
            rowRuns = rowRuns.concat([run]);
            run.start();
        });
    }
    function stopRows(): void {
        const runs = rowRuns;
        rowRuns = [];
        for (const run of runs) run.stop();
    }
    Component { id: rise; Translate {} }
    Component {
        id: rowEnter
        SequentialAnimation {
            id: run
            property Item row
            property Translate shift
            property int delay
            PauseAnimation { duration: run.delay }
            ParallelAnimation {
                NumberAnimation { target: run.row; property: "opacity"; to: 1; duration: Theme.motionRow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveRow }
                NumberAnimation { target: run.shift; property: "y"; to: 0; duration: Theme.motionRow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveRow }
            }
            onStopped: {
                if (run.row) run.row.opacity = 1;
                if (run.shift) run.shift.y = 0;
                root.rowRuns = root.rowRuns.filter(r => r !== run);
                run.destroy();
            }
        }
    }
    function focusContent(): void {
        // A FocusScope remembers its focused child, even after that child is
        // hidden. Return navigation to the sheet after committing an editor.
        const previous = keyTarget;
        if (previous && previous !== content) previous.focus = false;
        keyTarget = content;
        content.forceActiveFocus();
    }
    onVisibleChanged: {
        if (visible !== hintsRegistered) {
            Theme.visibleSheets = Math.max(0, Theme.visibleSheets + (visible ? 1 : -1));
            hintsRegistered = visible;
        }
        if (visible) {
            clearedByCompositor = false;
            opened();
            Qt.callLater(() => root.focusContent());
            enterSheet();
        } else {
            acquiredFocus = false;
            closing = false;
            enter.stop(); exit.stop();
            stopRows();
            if (!clearedByCompositor) refocus.restart();
            clearedByCompositor = false;
        }
    }
    // A sheet the UI host closes itself (its control clicked again, Esc, an action) ends the grab
    // while the keyboard is still on the sheet or the bar, and Hyprland then gives it to no window,
    // although the last one still shows as focused: typing goes nowhere, and clicking that window
    // does not bring the keyboard back. So hand it back, once the grab is gone and unless another
    // sheet has opened meanwhile. Focusing a window also moves the pointer to its centre, so warps
    // are off for that one dispatch: the pointer stays where the sheet was closed.
    Timer {
        id: refocus
        interval: 50
        // A workspace with no window has nothing to focus.
        onTriggered: {
            if (Theme.visibleSheets > 0) return;
            if (Hyprland.usingLua)
                Hyprland.dispatch("function() if not hl.get_active_window() then return end "
                    + "local warps = hl.get_config('cursor.no_warps'); hl.config({ cursor = { no_warps = true } }); "
                    + "hl.dispatch(hl.dsp.focus({ window = 'activewindow' })); hl.config({ cursor = { no_warps = warps } }) end");
            else if (Hyprland.activeToplevel) Hyprland.dispatch("focuswindow activewindow");
        }
    }
    // Where the open sheet sits on its screen, so notification popups move aside (Notifications).
    readonly property var area: visible && panel && panel.screen
        ? ({screen: panel.screen.name, x: panel.margins.left + anchor.rect.x, width: width}) : null
    onAreaChanged: Notifications.setSheetArea(root, area)
    Component.onDestruction: {
        if (hintsRegistered && Theme) Theme.visibleSheets = Math.max(0, Theme.visibleSheets - 1);
        if (Notifications) Notifications.setSheetArea(root, null);
    }
    function containsItem(item: Item): bool {
        for (let parent = item; parent; parent = parent.parent) if (parent === content) return true;
        return false;
    }
    // Qt cannot advance the inactive popup window's native focus chain when
    // a key was delivered to its whitelisted parent. Navigate within this sheet.
    function advanceFocus(forward: bool): void {
        const start = keyTarget || content;
        let candidate = start;
        for (let steps = 0; steps < 256; ++steps) {
            candidate = candidate.nextItemInFocusChain(forward);
            if (!candidate) return;
            if (containsItem(candidate) && candidate.visible && candidate.enabled && candidate.activeFocusOnTab) {
                keyTarget = candidate;
                candidate.forceActiveFocus(forward ? Qt.TabFocusReason : Qt.BacktabFocusReason);
                return;
            }
            if (candidate === start) return;
        }
    }
    Connections {
        target: content.Window.window
        function onActiveChanged(): void { if (content.Window.active) root.acquiredFocus = true; }
        function onActiveFocusItemChanged(): void {
            const window = content.Window.window;
            const item = window ? window.activeFocusItem : null;
            if (root.containsItem(item)) root.keyTarget = item;
        }
    }
    HyprlandFocusGrab {
        id: grab
        // Both windows belong to one interaction; the bar routes its keys back
        // to this sheet when Hyprland focuses the whitelisted parent surface.
        windows: root.acquiredFocus ? [root, root.panel] : [root]
        // Released as closing starts, so the keyboard is free while the sheet fades.
        active: root.backingWindowVisible && !root.closing
        onCleared: { if (root.closing) return; if (root.visible) root.clearedByCompositor = true; root.dismiss(); }
    }
    // Opening: the glass grows from its control (scale 0.92 → 1) and drops 8 px into place on a
    // spring while it fades in. Closing is quicker and plain: it fades, shrinks to 0.96 and lifts 4 px.
    Spring { id: grow; value: 1; target: 1; epsilon: .0005 }
    Spring { id: drop; epsilon: .02 }
    NumberAnimation { id: enter; target: surface; property: "opacity"; to: 1; duration: Theme.motionGlassFade; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveGlass }
    ParallelAnimation {
        id: exit
        NumberAnimation { target: surface; property: "opacity"; to: 0; duration: Theme.motionClose; easing.type: Easing.InCubic }
        NumberAnimation { target: grow; property: "value"; to: .96; duration: Theme.motionClose; easing.type: Easing.InCubic }
        NumberAnimation { target: drop; property: "value"; to: -4; duration: Theme.motionClose; easing.type: Easing.InCubic }
        onFinished: if (root.closing) root.visible = false
    }
    GlassSurface {
        id: surface
        y: Theme.gap
        width: parent.width; height: root.glassHeight
        // Pages sliding sideways stop at the glass's edge.
        clip: true
        transform: [
            Scale { origin.x: Math.max(0, Math.min(surface.width, root.originX)); origin.y: 0; xScale: grow.value; yScale: grow.value },
            Translate { y: drop.value }
        ]
        property color sheetTone: root.tone
        material: "sheet"
        Loader {
            anchors.fill: parent
            active: !!root.backdrop && root.visible
            sourceComponent: root.backdrop
        }
        FocusScope {
            id: content
            // Hints of controls in here show while the sheet is open (Hint.inSheet).
            objectName: "q0-sheet"
            anchors.fill: parent; anchors.margins: Theme.inset
            focus: true
            Keys.priority: Keys.BeforeItem
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape) { if (root.canGoBack) root.backRequested(); else root.dismiss(); event.accepted = true; }
                else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) { root.advanceFocus(event.key === Qt.Key_Tab && !(event.modifiers & Qt.ShiftModifier)); event.accepted = true; }
                else { event.accepted = false; root.navigationKey(event); }
            }
            RowLayout {
                id: heading
                visible: root.headed
                width: parent.width; height: root.headed ? Theme.controlHeight : 0; spacing: Theme.gap
                UiText { text: root.title; role: "title"; color: Theme.palette.bright; Layout.minimumWidth: 0; elide: Text.ElideRight }
                UiText {
                    visible: text.length > 0
                    text: root.subtitle; role: "body"; color: Theme.palette.muted
                    Layout.fillWidth: true; Layout.minimumWidth: 0; elide: Text.ElideRight
                }
                Item { visible: !root.subtitle.length; Layout.fillWidth: true }
                Loader { active: !!root.headerActions; visible: active; sourceComponent: root.headerActions }
            }
            Loader {
                id: body
                anchors.top: heading.bottom; anchors.topMargin: root.headed ? Theme.headerGap : 0
                width: parent.width
                active: root.visible
                sourceComponent: root.sheetBody
                // New content arrives row by row.
                onLoaded: if (root.visible && root.rowsFor !== item) root.enterRows()
            }
        }
    }
}
