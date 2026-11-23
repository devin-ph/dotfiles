pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Recording the screen (GLOSSARY: Recording). The capture overlay, set to record, picks what to
// record and calls start(); scripts/record.py, started detached so a recording outlives a reload
// of the UI host, runs wf-recorder into ~/Videos/Recordings and sends the toast when it stops.
// It writes its state to $XDG_RUNTIME_DIR/q0-capture/recording.json, which this reads at start
// and every second while a recording starts or runs: the bar shows the elapsed time and stops it,
// as do Shift+Print and the launcher's command. A window is recorded as the area it covers when
// the recording starts: wf-recorder records outputs, not windows.
Singleton {
    id: root
    readonly property string stateFile: Capture.runDir + "/recording.json"
    readonly property string saveDir: Quickshell.env("HOME") + "/Videos/Recordings"
    // wf-recorder's pid while it runs (0 otherwise), checked against /proc.
    property int pid: 0
    property bool alive: false
    property real started: 0
    property string file: ""
    // Between start() and the script's first state: well under a second, unless something hangs.
    property real requested: 0
    readonly property bool starting: requested > 0
    readonly property bool recording: pid > 0 && alive
    property int elapsed: 0
    readonly property string elapsedText: {
        const s = Math.max(0, elapsed);
        const pad = n => (n < 10 ? "0" : "") + n;
        return s >= 3600 ? Math.floor(s / 3600) + ":" + pad(Math.floor(s % 3600 / 60)) + ":" + pad(s % 60)
            : Math.floor(s / 60) + ":" + pad(s % 60);
    }

    function stamp(): string { return Qt.formatDateTime(new Date(), "yyyyMMdd-HHmmss"); }
    // `rect`: global logical pixels {x, y, w, h}, or null for the whole of `output`. `audio`:
    // none, system, mic or both.
    function start(rect: var, output: string, audio: string): bool {
        if (recording || starting) return false;
        const target = rect ? ["-g", Math.round(rect.x) + "," + Math.round(rect.y) + " " + Math.round(rect.w) + "x" + Math.round(rect.h)]
            : ["-o", output];
        file = saveDir + "/Recording-" + stamp() + ".mp4";
        requested = Date.now();
        Quickshell.execDetached([Quickshell.shellPath("scripts/record.py"), stateFile, file, audio || "none", "--"].concat(target));
        tick();
        return true;
    }
    function stop(): void {
        if (recording) Quickshell.execDetached(["kill", "-INT", String(pid)]);
    }
    function read(text: string): void {
        let data = null;
        try { data = JSON.parse(text); } catch (e) { return; }
        if (!data || typeof data.pid !== "number") return;
        // A state older than the request is the last recording's.
        if (starting && data.started < requested - 1000) return;
        requested = 0;
        pid = data.pid;
        started = data.started || 0;
        file = data.file || "";
        if (pid > 0) proc.reload(); else alive = false;
        elapsed = recording ? Math.round((Date.now() - started) / 1000) : 0;
    }
    function inspection(): var {
        return {recording: recording, starting: starting, pid: pid, file: file, elapsed: elapsedText};
    }
    function tick(): void {
        // The script failed before its first state: give up waiting.
        if (starting && Date.now() - requested > 15000) requested = 0;
        state.reload();
    }

    FileView {
        id: state
        path: root.stateFile
        printErrors: false
        onLoaded: root.read(text())
        onLoadFailed: { root.pid = 0; root.alive = false; }
    }
    // wf-recorder itself: gone (or another program by now) means the recording is over, even if
    // the script died before it could say so.
    FileView {
        id: proc
        path: root.pid > 0 ? "/proc/" + root.pid + "/comm" : ""
        printErrors: false
        onLoaded: root.alive = text().trim() === "wf-recorder"
        onLoadFailed: root.alive = false
    }
    Timer {
        interval: root.starting ? 250 : 1000
        running: root.starting || root.recording
        repeat: true
        onTriggered: root.tick()
    }
}
