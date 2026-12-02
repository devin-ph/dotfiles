pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Taking a capture (GLOSSARY: Capture, Capture overlay). `open` freezes the focused screen (a grim
// frame of it, drawn by CaptureWindow, layer q0-capture) and the overlay's buttons pick the mode:
// region (drag), window (click the outlined window: its own content, captured by its toplevel
// handle even where other windows cover it) or the whole screen at once. The capture is copied
// at once and a toast with its thumbnail offers the annotator (Notifications' capture handler).
// Captures are temporary files in $XDG_RUNTIME_DIR/q0-capture until saved from the annotator.
// Set to record (Shift+Print, or the toolbar's switch), the same choice starts a recording
// instead (Recorder), with system audio and the microphone off until switched on for this one.
// IPC target `capture`: open, openAfter(ms) (the launcher entry waits for the launcher to fade),
// record (opens set to record, or stops the recording that runs), cancel, region(x, y, w, h) and
// screen (while selecting), annotate(path), inspect.
Singleton {
    id: root
    // "" · freezing (grabbing the frame) · selecting (overlay shown) · taking (writing the capture)
    property string phase: ""
    readonly property bool selecting: phase === "selecting"
    property string mode: "region"
    // Record instead of capturing, and what to record with the video.
    property bool record: false
    property bool systemAudio: false
    property bool microphone: false
    property var screen: null
    property real scale: 1
    property string frame: ""
    property int frameRevision: 0
    // Windows on the screen's visible workspaces, topmost first, in screen-local logical pixels.
    property var windows: []
    // Where each capture came from on screen ({x, y, w, h, screen, full}).
    property var origins: ({})
    property string error: ""
    readonly property string runDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/q0-capture"
    readonly property string saveDir: Quickshell.env("HOME") + "/Pictures/Screenshots"
    readonly property string inhibitor: "q0-capture"

    Component { id: jobComponent; Job {} }
    function run(argv: var, done: var): void {
        const job = jobComponent.createObject(root, {command: argv, done: done || null});
        job.running = true;
    }
    function sh(script: string, args: var, done: var): void { run(["sh", "-c", script, "sh"].concat(args || []), done); }
    // Capture's toasts: named and iconed by the launcher entry (q0-capture.desktop); x-q0-preview
    // asks the card for a wide preview of image-path, x-q0-detail for a figure beside the title
    // (NotificationCard).
    function notify(args: var): void { Quickshell.execDetached(["notify-send", "-a", "Capture", "-h", "string:desktop-entry:q0-capture"].concat(args)); }
    function stamp(): string { return Qt.formatDateTime(new Date(), "yyyyMMdd-HHmmss-zzz"); }

    function openAfter(ms: int, kind: string): void { delay.kind = kind; delay.interval = Math.max(0, ms); delay.restart(); }
    Timer { id: delay; property string kind: "capture"; onTriggered: root.open(kind) }
    // kind: "capture" or "record".
    function open(kind: string): void {
        if (phase !== "" || Annotator.visible) return;
        error = "";
        mode = "region";
        record = kind === "record" && !Recorder.recording && !Recorder.starting;
        systemAudio = false;
        microphone = false;
        screen = Quickshell.screens.find(s => Hyprland.focusedMonitor && s.name === Hyprland.focusedMonitor.name) || Quickshell.screens[0] || null;
        if (!screen) return;
        phase = "freezing";
        // Popups leave the frame first: hidden at once, then Hyprland fades their layer out.
        const popups = Notifications.popupsShown;
        Notifications.inhibit(inhibitor);
        if (popups) settle.restart(); else freeze();
    }
    Timer { id: settle; interval: 320; onTriggered: root.freeze() }
    function freeze(): void {
        const path = runDir + "/frame-" + stamp() + ".png";
        sh('mkdir -p -m 0700 "$1" && rm -f "$1"/frame-*.png && grim -l 0 -o "$2" "$3" ' +
           '&& printf \'{"clients":%s,"monitors":%s}\' "$(hyprctl -j clients)" "$(hyprctl -j monitors)"',
           [runDir, screen.name, path], (code, out) => {
            if (code !== 0) { fail("Could not freeze the screen."); return; }
            try { readLayout(JSON.parse(out)); } catch (e) { windows = []; scale = 1; }
            frame = path;
            frameRevision++;
            phase = "selecting";
        });
    }
    function readLayout(data: var): void {
        const monitor = data.monitors.find(m => m.name === screen.name);
        if (!monitor) { windows = []; return; }
        scale = monitor.scale || 1;
        const shown = [monitor.activeWorkspace ? monitor.activeWorkspace.id : null,
            monitor.specialWorkspace && monitor.specialWorkspace.name ? monitor.specialWorkspace.id : null];
        const special = shown[1];
        // Stacking: the special workspace, fullscreen, pinned and floating windows sit above
        // tiled ones; within a layer the most recently focused is on top.
        const layer = c => c.workspace.id === special ? 0 : c.fullscreen ? 1 : c.pinned ? 2 : c.floating ? 3 : 4;
        windows = data.clients
            .filter(c => c.mapped && !c.hidden && (shown.includes(c.workspace.id) || c.pinned && c.monitor === monitor.id))
            .sort((a, b) => layer(a) - layer(b) || a.focusHistoryID - b.focusHistoryID)
            .map(c => ({id: c.stableId || "", address: c.address, title: c.title || c.class || "Window", appClass: c.class || "",
                x: c.at[0] - monitor.x, y: c.at[1] - monitor.y, w: c.size[0], h: c.size[1]}));
    }
    // The topmost window under a screen-local point.
    function windowAt(x: real, y: real): var {
        return windows.find(w => x >= w.x && y >= w.y && x < w.x + w.w && y < w.y + w.h) || null;
    }
    function cancel(): void {
        delay.stop();
        settle.stop();
        if (phase === "taking") return;
        phase = "";
        Notifications.uninhibit(inhibitor);
    }
    function fail(message: string): void {
        error = message;
        phase = "";
        Notifications.uninhibit(inhibitor);
        notify(["-u", "critical", "Capture failed", message]);
    }
    function target(): string { return runDir + "/capture-" + stamp() + ".png"; }

    // Rectangles are screen-local logical pixels; the frame is in device pixels.
    function takeRegion(x: real, y: real, w: real, h: real): void {
        if (!selecting || w < 2 || h < 2) return;
        if (record) { startRecording({x: x, y: y, w: w, h: h}); return; }
        phase = "taking";
        const out = target(), s = scale;
        const px = Math.round(x * s), py = Math.round(y * s), pw = Math.max(1, Math.round(w * s)), ph = Math.max(1, Math.round(h * s));
        sh('magick "$1" -crop "$2" +repage "$3"', [frame, pw + "x" + ph + "+" + px + "+" + py, out],
           code => code === 0 ? finish(out, {x: x, y: y, w: w, h: h, kind: "Region"}) : fail("Could not crop the region."));
    }
    function takeWindow(win: var): void {
        if (!selecting || !win) return;
        if (record) { startRecording({x: win.x, y: win.y, w: win.w, h: win.h}); return; }
        phase = "taking";
        const out = target(), s = scale;
        const geometry = Math.round(win.w * s) + "x" + Math.round(win.h * s) + "+" + Math.round(win.x * s) + "+" + Math.round(win.y * s);
        // The window's own buffer; the visible pixels of the frame if its handle cannot be captured.
        sh('{ [ -n "$1" ] && grim -l 0 -T "$1" "$2"; } || magick "$3" -crop "$4" +repage "$2"', [win.id, out, frame, geometry],
           code => code === 0 ? finish(out, {x: win.x, y: win.y, w: win.w, h: win.h, kind: "Window"}) : fail("Could not capture the window."));
    }
    function takeScreen(): void {
        if (!selecting) return;
        if (record) { startRecording(null); return; }
        phase = "taking";
        const out = target();
        sh('cp "$1" "$2"', [frame, out],
           code => code === 0 ? finish(out, {x: 0, y: 0, w: screen.width, h: screen.height, full: true, kind: "Screen"}) : fail("Could not capture the screen."));
    }
    // A recording of `rect` (screen-local logical pixels, kept on the screen) or of the whole
    // screen. It starts once the overlay has faded (Hyprland fades its layer out), so the video
    // does not open on the frozen frame.
    function startRecording(rect: var): void {
        const s = screen;
        let area = null;
        if (rect) {
            const x = Math.max(0, rect.x), y = Math.max(0, rect.y);
            const w = Math.min(s.width, rect.x + rect.w) - x, h = Math.min(s.height, rect.y + rect.h) - y;
            if (w < 2 || h < 2) return;
            area = {x: s.x + x, y: s.y + y, w: w, h: h};
        }
        const audio = systemAudio && microphone ? "both" : systemAudio ? "system" : microphone ? "mic" : "none";
        sh('rm -f "$1"', [frame], null);
        frame = "";
        phase = "";
        Notifications.uninhibit(inhibitor);
        recordDelay.area = area;
        recordDelay.output = s.name;
        recordDelay.audio = audio;
        recordDelay.restart();
    }
    Timer {
        id: recordDelay
        interval: 320
        property var area: null
        property string output: ""
        property string audio: "none"
        onTriggered: Recorder.start(area, output, audio)
    }
    // Shift+Print and the launcher's command: stop the recording that runs, or choose one.
    function toggleRecording(ms: int): void {
        if (Recorder.recording) Recorder.stop();
        else if (ms > 0) openAfter(ms, "record");
        else open("record");
    }
    // Copy at once, then the toast with the file's own size (a window's buffer can differ from
    // its rectangle); old captures go after two hours (never the annotator's).
    function finish(path: string, rect: var): void {
        const next = Object.assign({}, origins);
        next[path] = Object.assign({screen: screen ? screen.name : ""}, rect);
        origins = next;
        sh('wl-copy --type image/png < "$1" >/dev/null 2>&1; rm -f "$2"; ' +
           'find "$3" -maxdepth 1 -name "capture-*.png" -mmin +120 ! -path "$4" -delete 2>/dev/null; ' +
           'magick identify -ping -format "%w %h" "$1" 2>/dev/null; true',
           [path, frame, runDir, Annotator.source || "-"], (code, out) => {
            frame = "";
            phase = "";
            Notifications.uninhibit(inhibitor);
            const px = out.trim().split(" ").map(Number);
            const size = px.length === 2 && px.every(n => n > 0) ? px[0] + " × " + px[1]
                : Math.round(rect.w * scale) + " × " + Math.round(rect.h * scale);
            notify(["-t", "5000", "--transient", "-h", "string:image-path:" + path, "-h", "boolean:x-q0-preview:true",
                "-h", "string:capture_path:" + path, "-h", "string:x-q0-detail:" + size, "Screenshot copied"]);
        });
    }
    function annotate(path: string): void {
        if (phase !== "") return;
        Annotator.open(path, origins[path] || null);
    }

    IpcHandler {
        target: "capture"
        function open(): void { root.open("capture"); }
        function openAfter(ms: int): void { root.openAfter(ms, "capture"); }
        function record(): void { root.toggleRecording(0); }
        function cancel(): void { root.cancel(); }
        // While the overlay is open: take a region (screen-local logical pixels) or the screen.
        function region(x: real, y: real, w: real, h: real): void { root.takeRegion(x, y, w, h); }
        function screen(): void { root.takeScreen(); }
        function annotate(path: string): void { root.annotate(path); }
        function inspect(): string {
            return JSON.stringify({phase: root.phase, mode: root.mode, record: root.record, systemAudio: root.systemAudio,
                microphone: root.microphone, recorder: Recorder.inspection(), screen: root.screen ? root.screen.name : null,
                scale: root.scale, frame: root.frame, windows: root.windows, error: root.error,
                annotator: Annotator.inspection(), pins: Pins.items});
        }
    }
}
