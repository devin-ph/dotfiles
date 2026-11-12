pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The annotator's model (GLOSSARY: Annotator), drawn by AnnotatorView in AnnotatorWindow (layer
// q0-annotator). A document is the capture plus brush strokes and a crop, kept in image pixels;
// the crop never destroys anything until the result is made (copy, save, pin). Undo and redo walk
// whole document states. A change is kept once copied, saved or pinned; closing with changes that
// are not kept asks first. Saving again in one session asks whether to overwrite the first file.
// Reading text runs on the capture inside the crop, without the strokes. Brush settings and the
// colour chosen before the current one persist (statePath annotator.json).
Singleton {
    id: root
    property bool visible: false
    property string source: ""
    property var origin: null
    property real imageWidth: 0
    property real imageHeight: 0
    // The document. Strokes: {points: [point], color, width, opacity}; crop: {x, y, w, h} or null.
    property var strokes: []
    property var crop: null
    property var history: []
    property int index: 0
    property int kept: 0
    readonly property bool dirty: index !== kept
    readonly property bool canUndo: index > 0
    readonly property bool canRedo: index < history.length - 1
    // brush · crop · pick (the eyedropper, which hands back to the brush after a pick)
    property string tool: "brush"
    property color brushColor: "#ef4444"
    property real brushWidth: 6
    property real brushOpacity: 1
    // The colour chosen before the current one (persisted): the brush row offers it beside the
    // current colour, so switching back is one click. A drag across the picker is one choice.
    property string previousColor: ""
    property bool choosing: false
    property string colorBefore: ""
    readonly property var swatches: ["#ef4444", "#f59e0b", "#10b981", "#06b6d4", "#ec4899", "#ffffff", "#111111"]
    property string savedPath: ""
    // {kind: "discard" | "save"} while a question is open.
    property var dialog: null
    property bool busy: false
    // AnnotatorView registers the item that renders the capture and its strokes at image size.
    property Item surface: null
    readonly property var cropRect: crop || {x: 0, y: 0, w: imageWidth, h: imageHeight}

    Component { id: jobComponent; Job {} }
    function sh(script: string, args: var, done: var): void {
        const job = jobComponent.createObject(root, {command: ["sh", "-c", script, "sh"].concat(args || []), done: done || null});
        job.running = true;
    }
    function notify(args: var): void {
        Quickshell.execDetached(["notify-send", "-a", "Capture", "-h", "string:desktop-entry:q0-capture", "-t", "3000", "--transient"].concat(args));
    }

    function open(path: string, rect: var, session: var): void {
        // The size comes from the view's image once it loads, which can be at once: reset it first.
        imageWidth = 0; imageHeight = 0;
        source = "";
        source = path;
        origin = rect;
        // A pin's session comes back as it was: strokes, crop, undo history, the saved file.
        const k = session || null;
        strokes = k ? k.strokes : []; crop = k ? k.crop : null;
        history = k ? k.history : [{strokes: [], crop: null}];
        index = k ? k.index : 0; kept = index;
        tool = "brush";
        savedPath = k ? k.savedPath : "";
        dialog = null;
        busy = false;
        visible = true;
    }
    function hide(): void { visible = false; dialog = null; }
    function close(): void {
        if (dialog) { dialog = null; return; }
        if (dirty) dialog = {kind: "discard"};
        else hide();
    }

    function commit(): void {
        // The kept state is gone once the redo branch it sat on is replaced.
        if (kept > index) kept = -1;
        const next = history.slice(0, index + 1);
        next.push({strokes: strokes, crop: crop});
        history = next;
        index = next.length - 1;
    }
    function restore(): void { const s = history[index]; strokes = s.strokes; crop = s.crop; }
    function undo(): void { if (canUndo && !busy) { index--; restore(); } }
    function redo(): void { if (canRedo && !busy) { index++; restore(); } }
    function addStroke(stroke: var): void {
        strokes = strokes.concat([stroke]);
        commit();
    }
    function setCrop(rect: var): void {
        const full = !rect || rect.x <= 0 && rect.y <= 0 && rect.w >= imageWidth && rect.h >= imageHeight;
        crop = full ? null : rect;
    }
    // A drag across the colour picker: the colour before it becomes the previous one at the end.
    function beginColor(): void { choosing = true; colorBefore = String(brushColor); }
    function endColor(): void {
        choosing = false;
        if (colorBefore && !Qt.colorEqual(colorBefore, brushColor)) previousColor = colorBefore;
        persist();
    }
    function setBrush(changes: var): void {
        if (changes.color !== undefined) {
            if (!choosing && !Qt.colorEqual(changes.color, brushColor)) previousColor = String(brushColor);
            brushColor = changes.color;
        }
        if (changes.width !== undefined) brushWidth = changes.width;
        if (changes.opacity !== undefined) brushOpacity = changes.opacity;
        persist();
    }

    // The eyedropper: the capture's own pixel (never the strokes), then back to the brush.
    function pickAt(x: real, y: real): void {
        sh('magick "$1" -format "$2" info:', [source, "%[hex:p{" + Math.floor(x) + "," + Math.floor(y) + "}]"], (code, out) => {
            const hex = out.trim().slice(0, 6).toLowerCase();
            if (code === 0 && /^[0-9a-f]{6}$/.test(hex)) setBrush({color: "#" + hex});
            tool = "brush";
        });
    }

    // The result: the surface rendered at image size, then cut to the crop.
    function render(done: var): void {
        if (!surface || busy) return;
        busy = true;
        const full = Capture.runDir + "/annotated-" + Capture.stamp() + ".png";
        const ok = surface.grabToImage(result => {
            if (!result.saveToFile(full)) { busy = false; notify(["Capture failed", "Could not render the annotation."]); return; }
            if (!crop) { done(full); return; }
            const out = full.replace(/\.png$/, "-crop.png");
            const c = crop;
            sh('magick "$1" -crop "$2" +repage "$3" && rm -f "$1"', [full, Math.round(c.w) + "x" + Math.round(c.h) + "+" + Math.round(c.x) + "+" + Math.round(c.y), out],
               code => code === 0 ? done(out) : (busy = false, notify(["Capture failed", "Could not crop the annotation."])));
        }, Qt.size(imageWidth, imageHeight));
        if (!ok) busy = false;
    }
    function copy(): void {
        const at = index;
        render(path => sh('wl-copy --type image/png < "$1" >/dev/null 2>&1', [path], code => {
            busy = false;
            if (code !== 0) { notify(["Capture failed", "Could not copy to the clipboard."]); return; }
            kept = at;
            notify(["-h", "string:image-path:" + path, "-h", "boolean:x-q0-preview:true", "Annotation copied", "Ready to paste anywhere"]);
        }));
    }
    function save(): void {
        if (busy) return;
        if (savedPath) dialog = {kind: "save"};
        else store(false);
    }
    // Saves into the screenshots folder: a new file named by the time, or over this session's.
    function store(overwrite: bool): void {
        dialog = null;
        const at = index;
        render(path => sh('set -e; mkdir -p "$2"; dest="$3"; ' +
            'if [ -z "$dest" ]; then base="$2/$(date +%Y-%m-%d_%H-%M-%S)"; dest="$base.png"; n=2; ' +
            'while [ -e "$dest" ]; do dest="$base-$n.png"; n=$((n+1)); done; fi; cp "$1" "$dest"; printf %s "$dest"',
            [path, Capture.saveDir, overwrite ? savedPath : ""], (code, out) => {
            busy = false;
            if (code !== 0 || !out) { notify(["Capture failed", "Could not save the capture."]); return; }
            savedPath = out;
            kept = at;
            notify(["-h", "string:image-path:" + out, "-h", "boolean:x-q0-preview:true", "-h", "string:capture_folder:" + Capture.saveDir,
                overwrite ? "Screenshot updated" : "Saved to Screenshots", out.split("/").pop() + " · Click to open the folder"]);
        }));
    }
    // Reads the text inside the crop (Vietnamese and English when Tesseract has both).
    function readText(): void {
        if (busy) return;
        busy = true;
        const c = cropRect;
        // Screen text is small for Tesseract: it reads it at twice the size.
        sh('set -e; in="$3"; if [ "$2" != full ]; then magick "$1" -crop "$2" +repage -resize 200% "$in"; ' +
           'else magick "$1" -resize 200% "$in"; fi; ' +
           'langs=eng; tesseract --list-langs 2>/dev/null | grep -qx vie && langs=vie+eng; ' +
           'text=$(tesseract "$in" stdout -l "$langs" 2>/dev/null); rm -f "$in"; ' +
           'if [ -n "$(printf %s "$text" | tr -d "[:space:]")" ]; then printf %s "$text" | wl-copy >/dev/null 2>&1; printf %s "$text"; fi',
           [source, crop ? Math.round(c.w) + "x" + Math.round(c.h) + "+" + Math.round(c.x) + "+" + Math.round(c.y) : "full",
            Capture.runDir + "/ocr-" + Capture.stamp() + ".png"], (code, out) => {
            busy = false;
            const lines = out.split("\n").map(l => l.trim()).filter(l => l.length);
            if (code !== 0) notify(["Capture failed", "Could not read text."]);
            else if (!lines.length) notify(["No text found", "Nothing readable in this capture"]);
            else notify(["Text copied", lines.slice(0, 3).join("\n") + (lines.length > 3 ? "\n…" : "")]);
        });
    }
    // Pins the result in its own floating window and closes the annotator.
    function pin(): void {
        const at = index;
        const c = cropRect;
        const session = {source: source, origin: origin, strokes: strokes, crop: crop, history: history, index: index, savedPath: savedPath};
        render(path => {
            busy = false;
            kept = at;
            Pins.add(path, Qt.size(c.w, c.h), Capture.scale, session);
            // The pin takes over: the annotator closes and a double-click on the pin reopens it.
            hide();
        });
    }

    FileView {
        id: settings
        path: Quickshell.statePath("annotator.json")
        blockLoading: true
        printErrors: false
        atomicWrites: true
        onLoaded: {
            try {
                const data = JSON.parse(text());
                if (/^#[0-9a-f]{6}$/i.test(data.color)) root.brushColor = data.color;
                if (data.width >= 1 && data.width <= 48) root.brushWidth = data.width;
                if (data.opacity >= .1 && data.opacity <= 1) root.brushOpacity = data.opacity;
                if (/^#[0-9a-f]{6}$/i.test(data.previous)) root.previousColor = data.previous;
            } catch (e) {}
        }
    }
    function persist(): void {
        settings.setText(JSON.stringify({color: String(brushColor), width: brushWidth, opacity: brushOpacity, previous: previousColor}) + "\n");
    }
    // `annotator` IPC target, for local checks: the toolbar's actions and a line or a crop.
    IpcHandler {
        target: "annotator"
        function inspect(): string { return JSON.stringify(root.inspection()); }
        function line(x1: real, y1: real, x2: real, y2: real): void {
            root.addStroke({points: [Qt.point(x1, y1), Qt.point(x2, y2)], color: String(root.brushColor), width: root.brushWidth, opacity: root.brushOpacity});
        }
        function cropTo(x: real, y: real, w: real, h: real): void { root.setCrop({x: x, y: y, w: w, h: h}); root.commit(); }
        function copy(): void { root.copy(); }
        function save(): void { root.save(); }
        function store(overwrite: bool): void { root.store(overwrite); }
        function readText(): void { root.readText(); }
        function pin(): void { root.pin(); }
        function close(): void { root.close(); }
        function undo(): void { root.undo(); }
    }
    function inspection(): var {
        return {visible: visible, source: source, origin: origin, size: [imageWidth, imageHeight], strokes: strokes.length,
            crop: crop, index: index, kept: kept, dirty: dirty, tool: tool, color: String(brushColor), width: brushWidth,
            opacity: brushOpacity, previousColor: previousColor, savedPath: savedPath, dialog: dialog, busy: busy};
    }
}
