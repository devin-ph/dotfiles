import QtQuick
import Quickshell.Io

// A one-shot process for the capture surfaces (Capture, Annotator): runs `command`, then calls
// `done(code, stdout, stderr)` once it has exited and both streams have ended, and destroys
// itself. Commands that leave a daemon behind (wl-copy) must close its streams themselves
// (`>/dev/null 2>&1`); the fallback timer only keeps a stuck stream from losing the callback.
Process {
    id: root
    property var done: null
    property int exitCode: -1
    property bool exited: false
    property int ended: 0
    property bool settled: false
    stdout: StdioCollector { id: out; onStreamFinished: root.streamEnded() }
    stderr: StdioCollector { id: err; onStreamFinished: root.streamEnded() }
    onExited: code => { root.exitCode = code; root.exited = true; fallback.start(); root.settle(); }
    function streamEnded(): void { ended++; settle(); }
    function settle(force: bool): void {
        if (settled || !exited || (ended < 2 && !force)) return;
        settled = true;
        try { if (done) done(exitCode, out.text, err.text); }
        finally { root.destroy(); }
    }
    readonly property Timer fallback: Timer { interval: 500; onTriggered: root.settle(true) }
}
