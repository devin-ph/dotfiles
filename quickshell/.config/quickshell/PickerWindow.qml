import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

// The wallpaper picker window: full screen on the focused screen, with exclusive keyboard focus
// while open. Layer namespace q0-picker. The selected wallpaper fills the screen, over the windows
// and the bar, as the desktop would show it (the backdrop), the bar is drawn over it in that
// wallpaper's palette (BarPreview), and the filmstrip (PickerView) lies on glass along the bottom.
// A new backdrop fades in over the last once it has loaded. The layer is opaque, so Hyprland has
// nothing to blur behind the glass: the window blurs the parts of the backdrop under the bar and
// the filmstrip itself and lays them under the glass (FrostPatch), as the capture overlay does.
// A click outside the filmstrip closes the picker. Before the desktop's own wallpaper goes to the
// Trash a dialog asks: Delete again confirms, Escape or a click outside it cancels.
// Opening, everything fades in over the desktop, starting from the wallpaper it shows, while the
// filmstrip drops 8 px into place on the sheet spring (the launcher's entrance); closing, it fades
// as the strip lifts 4 px, gives up the keyboard at once, and unmaps after.
PanelWindow {
    id: root
    screen: Quickshell.screens.find(s => Hyprland.focusedMonitor && s.name === Hyprland.focusedMonitor.name)
        || Quickshell.screens[0] || null
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "q0-picker"
    WlrLayershell.keyboardFocus: Picker.shown ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    visible: Picker.visible
    onVisibleChanged: if (visible) {
        if (backdrop.front && backdrop.front.path !== Picker.backdrop) {
            backdrop.front.opacity = 0;
            backdrop.front = null;
        }
        backdrop.show();
        stage.opacity = 0;
        drop.jump(-8);
        appear();
    }
    // Also when a key reopens it during its exit: it comes back from where the exit left it.
    function appear(): void {
        exit.stop();
        drop.to(0, Theme.springs.bloom);
        enter.restart();
        view.focusSearch();
        view.recentre();
    }
    Connections {
        target: Picker
        function onClosingChanged(): void {
            if (Picker.closing) { enter.stop(); drop.stop(); exit.restart(); }
            else if (Picker.visible) root.appear();
        }
    }
    Spring { id: drop; epsilon: .02 }
    Item {
        id: stage
        anchors.fill: parent
        // The top and the bottom of the backdrop, blurred, under the backdrop itself: only the
        // FrostPatches show them. The top one covers the bar and the blur's reach below it; the
        // bottom one the filmstrip wherever its entrance puts it, and the blur's reach above.
        ShaderEffectSource {
            id: topBand
            width: parent.width; height: barPreview.height + topFrost.blurMax
            visible: false
            sourceItem: backdrop
            sourceRect: Qt.rect(0, 0, width, height)
        }
        MultiEffect {
            id: topFrost
            width: topBand.width; height: topBand.height
            source: topBand
            autoPaddingEnabled: false
            blurEnabled: true
            blur: 1
            blurMax: 64
        }
        ShaderEffectSource {
            id: band
            x: 0; y: parent.height - height
            width: parent.width; height: sheet.height + sheet.margin + 8 + frost.blurMax
            visible: false
            sourceItem: backdrop
            sourceRect: Qt.rect(x, y, width, height)
        }
        MultiEffect {
            id: frost
            x: band.x; y: band.y; width: band.width; height: band.height
            source: band
            autoPaddingEnabled: false
            blurEnabled: true
            blur: 1
            blurMax: 64
        }
        // The backdrop behind the dialog, blurred, while it shows.
        ShaderEffectSource {
            id: dialogBand
            x: dialog.x - dialogFrost.blurMax; y: dialog.y - dialogFrost.blurMax
            width: dialog.width + dialogFrost.blurMax * 2; height: dialog.height + dialogFrost.blurMax * 2
            visible: false
            live: dialog.visible
            sourceItem: backdrop
            sourceRect: Qt.rect(x, y, width, height)
        }
        MultiEffect {
            id: dialogFrost
            x: dialogBand.x; y: dialogBand.y; width: dialogBand.width; height: dialogBand.height
            visible: dialog.visible
            source: dialogBand
            autoPaddingEnabled: false
            blurEnabled: true
            blur: 1
            blurMax: 64
        }
        // Two layers (BackdropLayer): the one loading the next wallpaper stays below until it is
        // ready, then comes in over the other. Hidden or still fading in, the backdrop changes
        // without the fade. The layer below is reloaded only once the one fading in covers the
        // screen, else the windows under the picker showed through both: a wallpaper chosen
        // mid-fade waits for the fade's end.
        Item {
            id: backdrop
            anchors.fill: parent
            readonly property string path: Picker.backdrop
            readonly property size decode: root.screen ? Qt.size(root.screen.width, root.screen.height) : Qt.size(1920, 1080)
            property Item front: null
            onPathChanged: show()
            function show(): void {
                if (fade.running) return;
                const back = front === a ? b : a;
                if (front && front.path === path) { back.path = ""; return; }
                back.path = path;
                if (back.ready) raise(back);
            }
            function raise(layer: Item): void {
                if (!path.length || layer.path !== path || layer === front) return;
                (layer === a ? b : a).z = 0;
                layer.z = 1;
                front = layer;
                fade.stop();
                if (Picker.shown && stage.opacity === 1) { layer.opacity = 0; fade.target = layer; fade.start(); }
                else layer.opacity = 1;
            }
            BackdropLayer {
                id: a
                anchors.fill: parent
                source: a.path.length ? view.fileUrl(a.path) : ""
                standIn: Picker.standIn(a.path, Picker.revision)
                decode: backdrop.decode
                animated: Picker.shown
                onReadyChanged: if (ready) backdrop.raise(a)
            }
            BackdropLayer {
                id: b
                anchors.fill: parent
                source: b.path.length ? view.fileUrl(b.path) : ""
                standIn: Picker.standIn(b.path, Picker.revision)
                decode: backdrop.decode
                animated: Picker.shown
                onReadyChanged: if (ready) backdrop.raise(b)
            }
            NumberAnimation { id: fade; property: "opacity"; to: 1; duration: Theme.motionGlow; easing.type: Easing.InOutSine; onFinished: backdrop.show() }
        }
        MouseArea {
            anchors.fill: parent
            onClicked: mouse => { if (!sheet.contains(mapToItem(sheet, mouse.x, mouse.y))) Picker.close(); }
        }
        BarPreview {
            id: barPreview
            width: parent.width
            screen: root.screen
            frost: topFrost
            animated: Picker.shown && stage.opacity === 1
        }
        Item {
            id: sheet
            // Compact floating Shoji gallery ribbon along the bottom edge (DESIGN.md §6.3).
            readonly property int margin: 18
            width: Math.min(parent.width - margin * 2, 1180)
            x: Math.round((parent.width - width) / 2)
            y: parent.height - height - margin + drop.value
            height: view.implicitHeight
            FrostPatch {
                anchors.fill: parent
                backdrop: frost
                radius: Theme.sheetRadius
                area: Qt.rect(sheet.x - band.x, sheet.y - band.y, sheet.width, sheet.height)
            }
            PickerView {
                id: view
                anchors.fill: parent
                focus: true
            }
        }
        // Modal: it takes the keyboard, and a click outside it cancels.
        MouseArea {
            anchors.fill: parent
            visible: dialog.visible
            onClicked: Picker.confirming = ""
        }
        Item {
            id: dialog
            readonly property bool asking: Picker.confirming.length > 0
            width: Math.max(320, title.implicitWidth + Theme.inset * 2); height: column.height + Theme.inset * 2
            x: Math.round((parent.width - width) / 2); y: Math.round((parent.height - height) / 2)
            opacity: asking ? 1 : 0
            visible: opacity > 0
            Behavior on opacity { NumberAnimation { duration: Theme.motionPopup; easing.type: Easing.OutCubic } }
            onAskingChanged: if (asking) forceActiveFocus(); else if (Picker.shown) view.focusSearch()
            Keys.onPressed: event => {
                event.accepted = true;
                if (event.key === Qt.Key_Delete && !event.isAutoRepeat) Picker.trash(Picker.confirming);
                else if (event.key === Qt.Key_Escape) Picker.confirming = "";
            }
            FrostPatch {
                anchors.fill: parent
                backdrop: dialogFrost
                radius: Theme.sheetRadius
                area: Qt.rect(dialogFrost.blurMax, dialogFrost.blurMax, dialog.width, dialog.height)
            }
            GlassSurface { anchors.fill: parent; material: "washi"; shadow: true }
            Column {
                id: column
                x: Theme.inset; y: Theme.inset
                width: dialog.width - Theme.inset * 2
                spacing: Theme.gap
                UiText { id: title; text: "Delete current wallpaper?"; role: "title" }
                UiText {
                    width: parent.width
                    text: Picker.confirming.split("/").pop()
                    role: "supporting"
                    elide: Text.ElideMiddle
                }
                Item { width: 1; height: Theme.gap }
                Row {
                    anchors.right: parent.right
                    spacing: Theme.gap
                    ControlButton {
                        implicitWidth: cancelRow.implicitWidth + padding * 2 + 8
                        onClicked: Picker.confirming = ""
                        contentItem: Item {
                            Row {
                                id: cancelRow
                                anchors.centerIn: parent
                                spacing: 7
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: escLabel.implicitWidth + 12; height: 22
                                    radius: Theme.markRadius
                                    color: Theme.palette.cardRaised
                                    border.width: 1; border.color: Theme.palette.edge
                                    UiText { id: escLabel; anchors.centerIn: parent; text: "Esc"; role: "caption"; color: Theme.palette.text }
                                }
                                UiText { anchors.verticalCenter: parent.verticalCenter; text: "Cancel"; role: "body" }
                            }
                        }
                    }
                    ControlButton {
                        implicitWidth: deleteRow.implicitWidth + padding * 2 + 8
                        selected: true
                        accent: Theme.palette.critical
                        onClicked: Picker.trash(Picker.confirming)
                        contentItem: Item {
                            Row {
                                id: deleteRow
                                anchors.centerIn: parent
                                spacing: 7
                                Rectangle {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: delLabel.implicitWidth + 12; height: 22
                                    radius: Theme.markRadius
                                    color: Theme.palette.cardRaised
                                    border.width: 1; border.color: Theme.palette.edge
                                    UiText { id: delLabel; anchors.centerIn: parent; text: "Del"; role: "caption"; color: Theme.palette.text }
                                }
                                UiText { anchors.verticalCenter: parent.verticalCenter; text: "Delete"; role: "body"; strong: true; color: Theme.palette.critical }
                            }
                        }
                    }
                }
            }
        }
    }
    NumberAnimation { id: enter; target: stage; property: "opacity"; to: 1; duration: Theme.motionGlassFade; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveGlass }
    ParallelAnimation {
        id: exit
        NumberAnimation { target: stage; property: "opacity"; to: 0; duration: Theme.motionClose; easing.type: Easing.InCubic }
        NumberAnimation { target: drop; property: "value"; to: -4; duration: Theme.motionClose; easing.type: Easing.InCubic }
        onFinished: Picker.closed()
    }
}
