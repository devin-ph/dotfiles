pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// What the OSD shows (spec: UI host; ticket 12). The key handlers (~/.local/bin/volume-control
// and brightness-control) change the level themselves, then call
//     qs -p ~/.config/quickshell ipc call osd display <kind> <percent> <muted>
// and fall back to a transient notification when this target does not answer. Nothing here
// goes through the notification server, so the OSD never fills the notification history.
Singleton {
    id: root
    readonly property int timeout: 1500
    readonly property var labels: ({volume: "Volume", microphone: "Microphone", brightness: "Brightness"})
    property bool visible: false
    property string kind: "volume"
    property int value: 0
    property bool muted: false
    property int serial: 0
    readonly property string label: labels[kind]
    readonly property string text: muted ? "Muted" : value + "%"
    readonly property string level: value < 34 ? "low" : value < 67 ? "medium" : "high"
    readonly property string icon: kind === "brightness" ? "display-brightness"
        : kind === "microphone" ? "microphone-sensitivity-" + (muted ? "muted" : level)
        : "audio-volume-" + (muted || value === 0 ? "muted" : level)
    function show(nextKind: string, percent: int, isMuted: bool): bool {
        if (!labels.hasOwnProperty(nextKind)) return false;
        kind = nextKind;
        value = Math.max(0, Math.min(100, percent));
        muted = nextKind !== "brightness" && isMuted;
        serial++;
        visible = true;
        hide.restart();
        // The bar's brightness reading polls; catch up with the key at once.
        if (nextKind === "brightness") Brightness.refresh();
        return true;
    }
    Timer { id: hide; interval: root.timeout; onTriggered: root.visible = false }
    IpcHandler {
        target: "osd"
        // Not "show": `qs ipc call osd show` would parse as the ipc show subcommand.
        function display(kind: string, percent: int, muted: bool): bool { return root.show(kind, percent, muted); }
        function inspect(): string {
            return JSON.stringify({visible: root.visible, kind: root.kind, value: root.value, muted: root.muted,
                label: root.label, icon: root.icon, text: root.text, serial: root.serial, timeout: root.timeout});
        }
    }
}
