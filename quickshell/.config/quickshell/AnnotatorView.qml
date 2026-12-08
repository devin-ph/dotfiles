pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

// The annotator's content (Annotator), filling its window. A header carries the tools on the left
// (brush, crop, pick a colour, in one group; undo and redo in another) and the actions on the
// right (read text, pin, save, copy as the main one, close). The capture sits fitted in the space
// below on the window's glass. A floating pill at the bottom holds what the tool needs: the
// brush's colours (fixed ones, the previous one, the current one), size and opacity, or the crop's
// size and reset. A chip in the corner tells the image size and the zoom. Scrolling zooms about
// the pointer (never below the fit), a middle drag pans. The crop tool shows the whole capture
// with the crop on it; the others show only the crop.
FocusScope {
    id: root
    property bool paletteOpen: false
    // Narrow windows (tiled beside others): header buttons show compact icons, and the pill drops
    // the opacity, then the fixed swatches (the previous and current colours stay). Zero Hints.
    readonly property bool narrow: width < 980
    readonly property bool pillRoomy: width >= 660
    function enter(): void {
        paletteOpen = false;
        area.reset();
        forceActiveFocus();
    }
    Keys.onPressed: event => {
        const ctrl = event.modifiers & Qt.ControlModifier, shift = event.modifiers & Qt.ShiftModifier;
        if (event.key === Qt.Key_Escape) {
            if (paletteOpen) paletteOpen = false; else Annotator.close();
        } else if (Annotator.dialog && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
            dialog.primary();
        } else if (Annotator.dialog) {
            return;
        } else if (ctrl && event.key === Qt.Key_Z) {
            if (shift) Annotator.redo(); else Annotator.undo();
        } else return;
        event.accepted = true;
    }
    Connections {
        target: Annotator
        function onToolChanged(): void { area.reset(); root.paletteOpen = false; }
        function onCropChanged(): void { if (Annotator.tool !== "crop") area.reset(); }
    }

    // The window's Washi work surface.
    Rectangle {
        anchors.fill: parent
        color: Theme.palette.washi
    }

    // Header.
    Item {
        id: header
        width: parent.width; height: 56
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width; height: 1
            color: Theme.palette.divider
        }
        Row {
            anchors.verticalCenter: parent.verticalCenter
            x: 12
            spacing: 10
            ToolGroup {
                LabelButton {
                    symbol: "local/paint-brush"; label: "Brush"; compact: root.narrow
                    selected: Annotator.tool === "brush"
                    onClicked: Annotator.tool = "brush"
                }
                LabelButton {
                    symbol: "local/crop"; label: "Crop"; compact: root.narrow
                    selected: Annotator.tool === "crop"
                    onClicked: Annotator.tool = Annotator.tool === "crop" ? "brush" : "crop"
                }
                LabelButton {
                    symbol: "local/eyedropper"; label: "Pick"; compact: root.narrow
                    selected: Annotator.tool === "pick"
                    onClicked: Annotator.tool = Annotator.tool === "pick" ? "brush" : "pick"
                }
            }
            ToolGroup {
                ControlButton {
                    symbol: "local/arrow-counter-clockwise"
                    Accessible.name: "Undo"
                    enabled: Annotator.canUndo && !Annotator.busy
                    onClicked: Annotator.undo()
                }
                ControlButton {
                    symbol: "local/arrow-clockwise"
                    Accessible.name: "Redo"
                    enabled: Annotator.canRedo && !Annotator.busy
                    onClicked: Annotator.redo()
                }
            }
        }
        Row {
            anchors.verticalCenter: parent.verticalCenter
            anchors.right: parent.right; anchors.rightMargin: 12
            spacing: 6
            LabelButton { symbol: "local/text-t"; label: "Read text"; compact: root.narrow; enabled: !Annotator.busy; onClicked: Annotator.readText() }
            LabelButton { symbol: "local/push-pin"; label: "Pin"; compact: root.narrow; enabled: !Annotator.busy; onClicked: Annotator.pin() }
            LabelButton { symbol: "local/floppy-disk"; label: "Save"; compact: root.narrow; enabled: !Annotator.busy; onClicked: Annotator.save() }
            PrimaryButton { symbol: "local/copy"; text: "Copy"; enabled: !Annotator.busy; onClicked: Annotator.copy() }
            RowDivider {}
            ControlButton { symbol: "window-close"; Accessible.name: "Close"; onClicked: Annotator.close() }
        }
    }

    // The capture.
    Item {
        id: area
        anchors { top: header.bottom; left: parent.left; right: parent.right; bottom: parent.bottom }
        clip: true
        // Room kept clear of the pill and the edges when fitting.
        readonly property real margin: 28
        readonly property real bottomRoom: pill.height + 36
        readonly property var full: ({x: 0, y: 0, w: Math.max(1, Annotator.imageWidth), h: Math.max(1, Annotator.imageHeight)})
        // What is shown: the whole capture while cropping, else the crop.
        readonly property var shown: Annotator.tool === "crop" || !Annotator.crop ? full : Annotator.crop
        readonly property real fit: Math.max(.01, Math.min((width - margin * 2) / shown.w, (height - margin - bottomRoom) / shown.h))
        property real zoom: 1
        property real panX: 0
        property real panY: 0
        readonly property real s: fit * zoom
        // The fitted capture is centred in the space above the pill.
        function baseX(scale: real): real { return width / 2 - (shown.x + shown.w / 2) * scale; }
        function baseY(scale: real): real { return (height - bottomRoom + margin) / 2 - (shown.y + shown.h / 2) * scale; }
        readonly property real ox: baseX(s) + panX
        readonly property real oy: baseY(s) + panY
        function reset(): void { zoom = 1; panX = 0; panY = 0; }
        function clampPan(): void {
            const lx = Math.max(0, (shown.w * s - (width - margin * 2)) / 2), ly = Math.max(0, (shown.h * s - (height - margin - bottomRoom)) / 2 + bottomRoom / 2);
            panX = Math.max(-lx, Math.min(lx, panX));
            panY = Math.max(-ly, Math.min(ly, panY));
        }
        onWidthChanged: clampPan()
        onHeightChanged: clampPan()

        RectangularShadow {
            anchors.fill: viewport
            visible: Annotator.imageWidth > 0
            radius: 2; blur: 28; spread: 0; offset.y: 8
            color: Theme.fade(Theme.palette.shadow, .55)
        }
        Item {
            id: viewport
            x: area.ox + area.shown.x * area.s; y: area.oy + area.shown.y * area.s
            width: area.shown.w * area.s; height: area.shown.h * area.s
            clip: true
            // The capture and its strokes at image size: what the result is rendered from.
            Item {
                id: content
                x: -area.shown.x * area.s; y: -area.shown.y * area.s
                width: Annotator.imageWidth; height: Annotator.imageHeight
                scale: area.s
                transformOrigin: Item.TopLeft
                Component.onCompleted: Annotator.surface = content
                Image {
                    id: picture
                    source: Annotator.source ? "file://" + Annotator.source : ""
                    cache: false
                    smooth: true
                    mipmap: true
                    onStatusChanged: if (status === Image.Ready) {
                        Annotator.imageWidth = implicitWidth;
                        Annotator.imageHeight = implicitHeight;
                        area.reset();
                    }
                }
                Repeater {
                    model: Annotator.strokes
                    delegate: AnnotationStroke { required property var modelData; stroke: modelData }
                }
                AnnotationStroke { stroke: input.live }
            }
        }
        Rectangle {
            x: viewport.x - 1; y: viewport.y - 1; width: viewport.width + 2; height: viewport.height + 2
            visible: Annotator.imageWidth > 0
            color: "transparent"
            border.width: 1
            border.color: Theme.fade(Theme.palette.text, .12)
        }

        // The crop while cropping: the outside dimmed, a frame with thirds and handles.
        Item {
            id: cropView
            visible: Annotator.tool === "crop" && Annotator.imageWidth > 0
            readonly property var c: Annotator.cropRect
            readonly property rect r: Qt.rect(area.ox + c.x * area.s, area.oy + c.y * area.s, c.w * area.s, c.h * area.s)
            Repeater {
                model: [
                    Qt.rect(viewport.x, viewport.y, viewport.width, cropView.r.y - viewport.y),
                    Qt.rect(viewport.x, cropView.r.y + cropView.r.height, viewport.width, viewport.y + viewport.height - cropView.r.y - cropView.r.height),
                    Qt.rect(viewport.x, cropView.r.y, cropView.r.x - viewport.x, cropView.r.height),
                    Qt.rect(cropView.r.x + cropView.r.width, cropView.r.y, viewport.x + viewport.width - cropView.r.x - cropView.r.width, cropView.r.height)
                ]
                delegate: Rectangle {
                    required property rect modelData
                    x: modelData.x; y: modelData.y; width: Math.max(0, modelData.width); height: Math.max(0, modelData.height)
                    color: Qt.rgba(0, 0, 0, .55)
                }
            }
            Repeater {
                model: [1 / 3, 2 / 3]
                delegate: Item {
                    id: third
                    required property real modelData
                    Rectangle { x: cropView.r.x + cropView.r.width * third.modelData; y: cropView.r.y; width: 1; height: cropView.r.height; color: Qt.rgba(1, 1, 1, .28) }
                    Rectangle { x: cropView.r.x; y: cropView.r.y + cropView.r.height * third.modelData; width: cropView.r.width; height: 1; color: Qt.rgba(1, 1, 1, .28) }
                }
            }
            Rectangle {
                x: cropView.r.x; y: cropView.r.y; width: cropView.r.width; height: cropView.r.height
                color: "transparent"
                border.width: 1.5
                border.color: "white"
            }
            Repeater {
                model: [[0, 0], [.5, 0], [1, 0], [0, .5], [1, .5], [0, 1], [.5, 1], [1, 1]]
                delegate: Rectangle {
                    required property var modelData
                    readonly property bool corner: modelData[0] !== .5 && modelData[1] !== .5
                    width: corner ? 12 : (modelData[0] === .5 ? 22 : 6); height: corner ? 12 : (modelData[1] === .5 ? 22 : 6)
                    radius: 3
                    x: cropView.r.x + cropView.r.width * modelData[0] - width / 2
                    y: cropView.r.y + cropView.r.height * modelData[1] - height / 2
                    color: "white"
                    border.width: 1
                    border.color: Qt.rgba(0, 0, 0, .45)
                }
            }
        }

        // The brush's footprint under the pointer.
        Rectangle {
            readonly property real d: Math.max(4, Annotator.brushWidth * area.s)
            visible: Annotator.tool === "brush" && input.containsMouse && !input.panning && !Annotator.dialog && !root.paletteOpen
            x: input.mouseX - d / 2; y: input.mouseY - d / 2
            width: d; height: d; radius: d / 2
            color: Theme.fade(Annotator.brushColor, .18 * Annotator.brushOpacity)
            border.width: 1.5
            border.color: "white"
            Rectangle { anchors.fill: parent; anchors.margins: -1.5; radius: width / 2; color: "transparent"; border.width: 1; border.color: Qt.rgba(0, 0, 0, .6) }
        }

        MouseArea {
            id: input
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            property var live: null
            property point last
            property point start
            property bool panning: false
            property point panFrom
            // Crop gesture: the handle taken and the crop it started from.
            property string handle: ""
            property var from: null
            property bool changed: false
            cursorShape: panning ? Qt.ClosedHandCursor
                : Annotator.tool === "brush" ? Qt.BlankCursor
                : Annotator.tool === "pick" ? Qt.CrossCursor
                : cursorFor(pressed ? handle : hit(mouseX, mouseY))
            function image(x: real, y: real): point { return area.mapToItem(content, x, y); }
            function clampPoint(p: point): point {
                return Qt.point(Math.max(0, Math.min(Annotator.imageWidth, p.x)), Math.max(0, Math.min(Annotator.imageHeight, p.y)));
            }
            function hit(x: real, y: real): string {
                const r = cropView.r, t = 10;
                const left = Math.abs(x - r.x) < t, right = Math.abs(x - r.x - r.width) < t;
                const top = Math.abs(y - r.y) < t, bottom = Math.abs(y - r.y - r.height) < t;
                const inX = x > r.x - t && x < r.x + r.width + t, inY = y > r.y - t && y < r.y + r.height + t;
                let h = "";
                if (inY && left) h += "l"; else if (inY && right) h += "r";
                if (inX && top) h += "t"; else if (inX && bottom) h += "b";
                if (h) return h;
                return x > r.x && x < r.x + r.width && y > r.y && y < r.y + r.height ? "move" : "new";
            }
            function cursorFor(h: string): int {
                return h === "lt" || h === "rb" ? Qt.SizeFDiagCursor : h === "rt" || h === "lb" ? Qt.SizeBDiagCursor
                    : h === "l" || h === "r" ? Qt.SizeHorCursor : h === "t" || h === "b" ? Qt.SizeVerCursor
                    : h === "move" ? Qt.SizeAllCursor : Qt.CrossCursor;
            }
            onPressed: mouse => {
                root.forceActiveFocus();
                if (Annotator.busy) return;
                if (mouse.button === Qt.MiddleButton) { panning = true; panFrom = Qt.point(mouse.x - area.panX, mouse.y - area.panY); return; }
                const p = image(mouse.x, mouse.y);
                if (Annotator.tool === "brush") {
                    start = p; last = p;
                    live = {points: [p], color: String(Annotator.brushColor), width: Annotator.brushWidth, opacity: Annotator.brushOpacity};
                } else if (Annotator.tool === "crop") {
                    handle = hit(mouse.x, mouse.y);
                    from = Object.assign({}, Annotator.cropRect, {px: clampPoint(p).x, py: clampPoint(p).y});
                    changed = false;
                } else if (Annotator.tool === "pick") {
                    if (p.x >= 0 && p.y >= 0 && p.x < Annotator.imageWidth && p.y < Annotator.imageHeight) Annotator.pickAt(p.x, p.y);
                }
            }
            onPositionChanged: mouse => {
                if (panning) {
                    area.panX = mouse.x - panFrom.x; area.panY = mouse.y - panFrom.y;
                    area.clampPan();
                    return;
                }
                if (!pressed) return;
                const p = image(mouse.x, mouse.y);
                if (live) {
                    if (mouse.modifiers & Qt.ShiftModifier) { live = Object.assign({}, live, {points: [start, p]}); return; }
                    // Smoothing: follow the pointer part of the way; drop sub-pixel steps.
                    const q = Qt.point(last.x + (p.x - last.x) * .5, last.y + (p.y - last.y) * .5);
                    if (Math.hypot(q.x - last.x, q.y - last.y) * area.s < 1.2) return;
                    last = q;
                    live = Object.assign({}, live, {points: live.points.concat([q])});
                } else if (from) {
                    const q = clampPoint(p), f = from, min = 8;
                    let x1 = f.x, y1 = f.y, x2 = f.x + f.w, y2 = f.y + f.h;
                    if (handle === "new") { x1 = f.px; y1 = f.py; x2 = q.x; y2 = q.y; }
                    else if (handle === "move") {
                        const dx = Math.max(-f.x, Math.min(Annotator.imageWidth - f.x - f.w, q.x - f.px));
                        const dy = Math.max(-f.y, Math.min(Annotator.imageHeight - f.y - f.h, q.y - f.py));
                        x1 += dx; x2 += dx; y1 += dy; y2 += dy;
                    } else {
                        if (handle.includes("l")) x1 = Math.min(q.x, x2 - min);
                        if (handle.includes("r")) x2 = Math.max(q.x, x1 + min);
                        if (handle.includes("t")) y1 = Math.min(q.y, y2 - min);
                        if (handle.includes("b")) y2 = Math.max(q.y, y1 + min);
                    }
                    const r = {x: Math.round(Math.min(x1, x2)), y: Math.round(Math.min(y1, y2)),
                        w: Math.round(Math.abs(x2 - x1)), h: Math.round(Math.abs(y2 - y1))};
                    if (r.w >= min && r.h >= min) { Annotator.setCrop(r); changed = true; }
                }
            }
            onReleased: mouse => {
                if (mouse.button === Qt.MiddleButton) { panning = false; return; }
                if (live) {
                    const points = live.points.length > 1 && !(mouse.modifiers & Qt.ShiftModifier)
                        ? live.points.concat([image(mouse.x, mouse.y)]) : live.points;
                    // A click leaves a dot.
                    const dot = points.length === 1 ? points.concat([Qt.point(points[0].x + .01, points[0].y)]) : points;
                    Annotator.addStroke(Object.assign({}, live, {points: dot}));
                    live = null;
                } else if (from) {
                    if (changed) Annotator.commit();
                    from = null; handle = "";
                }
            }
            onWheel: wheel => {
                const next = Math.max(1, Math.min(8, area.zoom * Math.pow(1.2, wheel.angleDelta.y / 120)));
                if (next === area.zoom) return;
                const s2 = area.fit * next;
                const ix = (wheel.x - area.ox) / area.s, iy = (wheel.y - area.oy) / area.s;
                area.zoom = next;
                area.panX = next === 1 ? 0 : wheel.x - ix * s2 - area.baseX(s2);
                area.panY = next === 1 ? 0 : wheel.y - iy * s2 - area.baseY(s2);
                area.clampPan();
            }
        }

        // Size and zoom.
        GlassSurface {
            anchors.right: parent.right; anchors.bottom: parent.bottom; anchors.margins: 14
            visible: Annotator.imageWidth > 0 && area.width - pill.width > 2 * (width + 28)
            material: "veil"
            radius: Theme.controlRadius
            width: info.implicitWidth + 18; height: 26
            UiText {
                id: info
                anchors.centerIn: parent
                role: "caption"; numeric: true
                text: Math.round(area.shown.w) + " × " + Math.round(area.shown.h) + "  ·  " + Math.round(area.s * 100) + "%"
            }
        }

        // The floating Washi tool pill (squircle geometry, gliding smoothly along Theme.springs.glide).
        GlassSurface {
            id: pill
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom; anchors.bottomMargin: 16
            material: "washi"
            radius: Theme.sheetRadius
            shadow: true
            Follow {
                id: pillWidth
                goal: (Annotator.tool === "crop" ? cropRow.implicitWidth : brushRow.implicitWidth) + 24
                spec: Theme.springs.glide
            }
            width: pillWidth.value
            height: 48
            MouseArea { anchors.fill: parent }
            Row {
                id: brushRow
                visible: Annotator.tool !== "crop"
                anchors.centerIn: parent
                spacing: 12
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.width >= 560
                    spacing: 4
                    Repeater {
                        model: Annotator.swatches
                        delegate: ColorSwatch { required property string modelData; value: modelData; size: 20 }
                    }
                }
                // The colour chosen before the current one, beside the current colour.
                RowDivider { visible: root.width >= 560 }
                ColorSwatch {
                    visible: Annotator.previousColor.length > 0
                    value: Annotator.previousColor || "#000000"
                    size: 20
                }
                // The current colour; opens the picker.
                Item {
                    id: currentColour
                    anchors.verticalCenter: parent.verticalCenter
                    width: 34; height: 34
                    Rectangle {
                        anchors.fill: parent
                        radius: Theme.controlRadius
                        color: root.paletteOpen ? Theme.fade(Theme.palette.primary, Theme.selectedAlpha)
                            : Theme.fade(Theme.palette.text, currentMouse.containsMouse ? Theme.hoverAlpha : 0)
                    }
                    Rectangle {
                        anchors.centerIn: parent
                        width: 22; height: 22; radius: 11
                        color: Annotator.brushColor
                        border.width: 2
                        border.color: Theme.palette.bright
                        SymbolIcon {
                            anchors.right: parent.right; anchors.bottom: parent.bottom
                            anchors.rightMargin: -6; anchors.bottomMargin: -6
                            width: 14; height: 14
                            name: "local/palette"
                            ink: Theme.palette.text
                        }
                    }
                    MouseArea {
                        id: currentMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.paletteOpen = !root.paletteOpen
                    }
                }
                RowDivider {}
                // Size, with the stroke drawn to scale beside it.
                Item {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 26; height: 26
                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.max(3, Math.min(24, Annotator.brushWidth / 2)); height: width; radius: width / 2
                        color: Annotator.brushColor
                        opacity: Annotator.brushOpacity
                    }
                }
                ControlSlider {
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.pillRoomy ? 120 : 80
                    from: 1; to: 48
                    level: Annotator.brushWidth
                    onCommitted: value => Annotator.setBrush({width: Math.round(value)})
                }
                UiText {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 36; text: Math.round(Annotator.brushWidth) + " px"; role: "caption"; numeric: true
                }
                RowDivider { visible: root.pillRoomy }
                SymbolIcon {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.pillRoomy
                    width: 16; height: 16
                    name: "local/drop-half"
                    ink: Theme.palette.muted
                }
                ControlSlider {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.pillRoomy
                    width: 100
                    from: 10; to: 100
                    level: Math.round(Annotator.brushOpacity * 100)
                    onCommitted: value => Annotator.setBrush({opacity: Math.round(value) / 100})
                }
                UiText {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: root.pillRoomy
                    width: 32; text: Math.round(Annotator.brushOpacity * 100) + "%"; role: "caption"; numeric: true
                }
            }
            Row {
                id: cropRow
                visible: Annotator.tool === "crop"
                anchors.centerIn: parent
                spacing: 12
                SymbolIcon { anchors.verticalCenter: parent.verticalCenter; width: 16; height: 16; name: "local/crop"; ink: Theme.palette.muted }
                RowDivider {}
                UiText {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Math.round(Annotator.cropRect.w) + " × " + Math.round(Annotator.cropRect.h)
                    role: "label"; numeric: true
                }
                RowDivider {}
                LabelButton {
                    anchors.verticalCenter: parent.verticalCenter
                    symbol: "local/arrows-out-simple"; label: "Reset"
                    enabled: !!Annotator.crop
                    onClicked: { Annotator.setCrop(null); Annotator.commit(); }
                }
                LabelButton {
                    anchors.verticalCenter: parent.verticalCenter
                    symbol: "local/paint-brush"; label: "Done"
                    onClicked: Annotator.tool = "brush"
                }
            }
        }

        // A click anywhere else closes the colour picker.
        MouseArea {
            anchors.fill: parent
            visible: root.paletteOpen
            onPressed: root.paletteOpen = false
        }
        GlassSurface {
            id: pickerSheet
            readonly property bool shown: root.paletteOpen && Annotator.tool !== "crop"
            visible: opacity > 0.01
            opacity: shown ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.motionGlassFade; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveGlass } }
            Spring { id: pickerBloom; value: .95; target: .95; epsilon: .0005 }
            onShownChanged: pickerBloom.to(shown ? 1 : .95, Theme.springs.bloom)
            scale: pickerBloom.value
            transformOrigin: Item.Bottom
            material: "washi"
            radius: Theme.sheetRadius
            shadow: true
            width: spectrum.implicitWidth + 28; height: spectrum.implicitHeight + 28
            x: Math.max(12, Math.min(parent.width - width - 12, currentColour.mapToItem(area, 0, 0).x + currentColour.width / 2 - width / 2))
            y: pill.y - height - 10
            MouseArea { anchors.fill: parent }
            ColorSpectrum {
                id: spectrum
                x: 14; y: 14
                current: Annotator.brushColor
                onPicked: value => Annotator.setBrush({color: value})
                onDragStarted: Annotator.beginColor()
                onDragEnded: Annotator.endColor()
            }
        }
    }

    // The question: discard unkept changes, or overwrite the saved file.
    Rectangle {
        anchors.fill: parent
        visible: !!Annotator.dialog
        color: Theme.palette.scrim
        MouseArea { anchors.fill: parent }
        GlassSurface {
            id: dialog
            readonly property bool discard: !!Annotator.dialog && Annotator.dialog.kind === "discard"
            function primary(): void { if (discard) Annotator.dialog = null; else Annotator.store(false); }
            anchors.centerIn: parent
            material: "washi"
            radius: Theme.sheetRadius
            shadow: true
            width: 380; height: dialogColumn.implicitHeight + 40
            Column {
                id: dialogColumn
                x: 20; y: 20
                width: parent.width - 40
                spacing: 6
                UiText {
                    text: dialog.discard ? "Discard your changes?" : "Save again"
                    role: "title"
                }
                UiText {
                    visible: !dialog.discard
                    width: parent.width
                    elide: Text.ElideMiddle
                    role: "body"; color: Theme.palette.muted
                    text: Annotator.savedPath.split("/").pop()
                }
                Item { width: 1; height: 12 }
                Row {
                    anchors.right: parent.right
                    spacing: 8
                    ControlButton {
                        text: dialog.discard ? "Discard" : "Overwrite"
                        implicitWidth: 110
                        ink: dialog.discard ? Theme.palette.critical : Theme.palette.text
                        onClicked: if (dialog.discard) Annotator.hide(); else Annotator.store(true)
                    }
                    PrimaryButton {
                        text: dialog.discard ? "Keep editing" : "Save as new"
                        onClicked: dialog.primary()
                    }
                }
            }
        }
    }
}
