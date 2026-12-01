pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The input method fcitx5 types with, for the bar: Vietnamese (Unikey) or the plain keyboard.
// fcitx5 announces no change on D-Bus, so one long-lived reader asks fcitx5-remote twice a
// second and reports only a change. The state is shared by every window (ShareInputState=All in
// the fcitx5 config), so it is one state for the whole session.
Singleton {
    id: root
    // fcitx5 running: 1 when the plain keyboard types, 2 when an input method does.
    property int state: 0
    property string name: ""
    readonly property bool available: state > 0
    readonly property bool active: state === 2 && !name.startsWith("keyboard-")
    // A short code for the bar and a name for its hint.
    readonly property string code: active ? (({unikey: "VI", bamboo: "VI"})[name] || name.slice(0, 2).toUpperCase())
        : (({us: "EN", gb: "EN"})[layout] || layout.toUpperCase().slice(0, 2) || "EN")
    readonly property string layout: name.startsWith("keyboard-") ? name.slice(9) : "us"
    readonly property string label: active ? (name === "unikey" ? "Vietnamese · Unikey" : name) : "English · " + layout.toUpperCase()
    function toggle(): void {
        if (!available) return;
        // Shown at once; the reader, started afresh a moment later, confirms it.
        state = state === 2 ? 1 : 2;
        Quickshell.execDetached(["fcitx5-remote", "-t"]);
        resync.restart();
    }
    Timer { id: resync; interval: 800; onTriggered: { reader.running = false; reader.running = true; } }
    function configure(): void { Quickshell.execDetached(["fcitx5-configtool"]); }
    Process {
        id: reader
        running: true
        command: ["sh", "-c", 'last=; while :; do s="$(fcitx5-remote 2>/dev/null || echo 0) $(fcitx5-remote -n 2>/dev/null)"; '
            + '[ "$s" != "$last" ] && echo "$s" && last=$s; sleep 0.5; done']
        stdout: SplitParser {
            onRead: line => {
                const [state, name] = line.trim().split(" ");
                root.state = Number(state) || 0;
                root.name = name || "";
            }
        }
    }
}
