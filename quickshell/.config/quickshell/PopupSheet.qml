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
    // The corner the sheet grows from as it opens: the side of the island it is attached to.
    property int origin: Item.Top
    // The sheet's own colour, which its controls take (Theme.toneFor).
    property color tone: Theme.palette.primary
    property Component sheetBody
    // Controls in the heading, before the close button (the control centre's Clear all).
    property Component headerActions: null
    property bool acquiredFocus: false
    // Set while Hyprland ends the grab itself (a click outside the sheet), which hands the
    // keyboard to whatever was clicked.
    property bool clearedByCompositor: false
    property bool hintsRegistered: false
    readonly property Item keyScope: content
    property Item keyTarget: content
    readonly property bool hasKeyboardFocus: content.activeFocus
    readonly property bool grabActive: grab.active
    signal opened()
    signal navigationKey(var event)
    anchor.window: panel
    anchor.rect.y: panel.height + Theme.gap
    visible: false
    grabFocus: false
    color: "transparent"
    // Every sheet is one width. Nothing is drawn outside the glass: Hyprland blurs a popup's whole
    // rectangle, so a drop shadow would show as a blurred halo.
    implicitWidth: Theme.sheetWidth
    readonly property real openHeight: Math.ceil((Theme.inset * 2 + Theme.controlHeight + Theme.headerGap + (body.item ? (body.item as Item).implicitHeight : 0)) / 4) * 4
    // The height while hidden is the last open one: the body unloads as the sheet closes, and a
    // shrink before the unmap squashes the last frame into the header strip as Hyprland fades it out.
    property real heldHeight: 0
    onOpenHeightChanged: if (visible) heldHeight = openHeight
    implicitHeight: visible ? openHeight : heldHeight
    // The open sheet shows another body (the controls sheet's views): it enters again, as if opened.
    function reenter(): void { enter.restart(); }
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
            enter.restart();
        } else {
            acquiredFocus = false;
            enter.stop();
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
        active: root.backingWindowVisible
        onCleared: { if (root.visible) root.clearedByCompositor = true; root.visible = false; }
    }
    ParallelAnimation {
        id: enter
        NumberAnimation { target: surface; property: "opacity"; from: 0; to: 1; duration: Theme.motionPopup; easing.type: Easing.OutCubic }
        NumberAnimation { target: surface; property: "scale"; from: .97; to: 1; duration: Theme.motionPopup; easing.type: Easing.OutCubic }
    }
    GlassSurface {
        id: surface
        anchors.fill: parent
        transformOrigin: root.origin
        property color sheetTone: root.tone
        material: "sheet"
        FocusScope {
            id: content
            // Hints of controls in here show while the sheet is open (Hint.inSheet).
            objectName: "q0-sheet"
            anchors.fill: parent; anchors.margins: Theme.inset
            focus: true
            Keys.priority: Keys.BeforeItem
            Keys.onPressed: event => {
                if (event.key === Qt.Key_Escape) { root.visible = false; event.accepted = true; }
                else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) { root.advanceFocus(event.key === Qt.Key_Tab && !(event.modifiers & Qt.ShiftModifier)); event.accepted = true; }
                else { event.accepted = false; root.navigationKey(event); }
            }
            RowLayout {
                id: heading
                width: parent.width; height: Theme.controlHeight; spacing: Theme.gap
                UiText { text: root.title; role: "title"; color: Theme.palette.bright; Layout.minimumWidth: 0; elide: Text.ElideRight }
                UiText {
                    visible: text.length > 0
                    text: root.subtitle; role: "body"; color: Theme.palette.muted
                    Layout.fillWidth: true; Layout.minimumWidth: 0; elide: Text.ElideRight
                }
                Item { visible: !root.subtitle.length; Layout.fillWidth: true }
                Loader { active: !!root.headerActions; visible: active; sourceComponent: root.headerActions }
                ControlButton {
                    Keys.forwardTo: [content]
                    symbol: "window-close"; category: "ui"
                    hint: "Close · Escape"; Accessible.name: "Close " + root.title
                    onClicked: root.visible = false
                }
            }
            Loader {
                id: body
                anchors.top: heading.bottom; anchors.topMargin: Theme.headerGap
                width: parent.width
                active: root.visible
                sourceComponent: root.sheetBody
            }
        }
    }
}
