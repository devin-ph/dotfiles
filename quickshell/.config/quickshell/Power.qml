pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// The power overlay's model: which screen shows it and the session actions it runs.
// PowerView draws it in PowerWindow (layer q0-power). Lock and sleep run on a click; log out, reboot
// and power off run once their tile has been held (PowerTile). The overlay opens from the bar's
// power control and with Super+Escape (`ui-host-toggle power`); the launcher's log out, reboot and
// power off commands open it at that switch (`at`). Super+Tab locks through `ui-host-lock`. The
// `power` IPC target: toggle, openAt(kind), lock, close, inspect.
Singleton {
    id: root
    property bool visible: false
    property var screen: null
    property string error: ""
    property string running: ""
    // Lock or sleep, waiting for the overlay to be gone before it runs: hyprlock (also locking
    // before sleep) screenshots the screen for its background, so the overlay and its blur must
    // have left it first.
    property string pending: ""
    // The switch that has keyboard focus when the overlay opens ("" = the first, unmarked).
    property string at: ""
    readonly property var kinds: ["lock", "sleep", "logout", "reboot", "poweroff"]
    readonly property bool busy: action.running
    function open(target: var): void { openAt(target, ""); }
    function openAt(target: var, kind: string): void {
        if (pending) return;
        screen = target || Quickshell.screens.find(s => Hyprland.focusedMonitor && s.name === Hyprland.focusedMonitor.name) || Quickshell.screens[0] || null;
        error = "";
        const next = kinds.includes(kind) ? kind : "";
        // Already open: focus moves to the new switch (PowerView follows `at`).
        if (next !== at) at = next; else if (visible) atChanged();
        visible = true;
    }
    // Lock or sleep from anywhere (the overlay, the launcher, Super+Tab): the overlay's layer, or
    // the caller's, leaves the screen first.
    function lock(): void { leave("lock"); }
    function sleep(): void { leave("sleep"); }
    function leave(kind: string): void {
        if (pending) return;
        pending = kind;
        if (visible) close(); else settle.restart();
    }
    function close(): void { visible = false; }
    function toggle(target: var): void { if (visible) close(); else open(target); }
    function run(kind: string): void {
        if (busy || pending || !kinds.includes(kind)) return;
        error = "";
        if (kind === "lock" || kind === "sleep") { leave(kind); return; }
        if (kind === "logout") { close(); Hyprland.dispatch(Hyprland.usingLua ? "hl.dsp.exit()" : "exit"); return; }
        running = kind;
        action.command = ["/usr/bin/systemctl", kind];
        action.running = true;
    }
    // PowerWindow calls this once its layer is unmapped (veil faded out).
    function unmapped(): void { if (pending) settle.restart(); }
    // Hyprland still fades the unmapped layer out (layersOut 1.5 → 150 ms, fadeLayersOut
    // 1.39 → 139 ms in hypr/animations.lua); wait that out plus a few frames.
    Timer {
        id: settle
        interval: 250
        onTriggered: {
            const kind = root.pending;
            root.pending = "";
            if (kind === "lock") Quickshell.execDetached(["hyprlock"]);
            else if (kind === "sleep") Quickshell.execDetached(["/usr/bin/systemctl", "suspend"]);
        }
    }
    Process {
        id: action
        stdout: StdioCollector {}
        stderr: StdioCollector { id: actionError }
        onExited: code => {
            if (code === 0) root.close();
            else root.error = (root.running === "reboot" ? "Reboot" : "Power off") + " failed. " + actionError.text.trim().slice(0, 240);
            root.running = "";
        }
    }
    IpcHandler {
        target: "power"
        function toggle(): void { root.toggle(null); }
        function openAt(kind: string): void { root.openAt(null, kind); }
        function lock(): void { root.lock(); }
        function close(): void { root.close(); }
        function inspect(): string {
            return JSON.stringify({visible: root.visible, screen: root.screen ? root.screen.name : null, at: root.at, busy: root.busy, running: root.running, error: root.error});
        }
    }
}
