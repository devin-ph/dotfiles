pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// What the OSD shows. The key handlers (~/.local/bin/volume-control
// and brightness-control) change the level themselves, then call
//     qs -p ~/.config/quickshell ipc call osd display <kind> <percent> <muted>
// and fall back to a transient notification when this target does not answer. Nothing here
// goes through the notification server, so the OSD never fills the notification history.
// Two kinds come from keys the firmware handles itself, which no bind sees: the keyboard
// backlight and the performance profile (Fn+F5), reported by scripts/fn-keys.py: the backlight in
// steps, the profile as its place among the three (OsdCard). A profile the UI host set itself (the
// control centre, the launcher) is not shown.
Singleton {
    id: root
    readonly property int timeout: 1500
    property bool visible: false
    property string kind: "volume"
    property int value: 0
    property bool muted: false
    property int serial: 0
    // The keyboard backlight's level in steps instead of a percentage; 0 for the other levels.
    property int steps: 0
    property int step: 0
    property string profile: ""
    readonly property var profileEntry: Performance.profiles.find(p => p.key === profile) || null
    readonly property string text: muted ? "Muted" : kind === "profile" ? (profileEntry ? profileEntry.label : profile)
        : kind === "keyboard" ? (step === 0 ? "Off" : step + "/" + steps) : value + "%"
    readonly property string level: value < 34 ? "low" : value < 67 ? "medium" : "high"
    readonly property string icon: kind === "brightness" ? "display-brightness"
        : kind === "keyboard" ? "input-keyboard"
        : kind === "profile" ? (profileEntry ? profileEntry.symbol : "local/gauge")
        : kind === "microphone" ? "microphone-sensitivity-" + (muted ? "muted" : level)
        : "audio-volume-" + (muted || value === 0 ? "muted" : level)
    function present(nextKind: string): void {
        kind = nextKind;
        serial++;
        visible = true;
        hide.restart();
    }
    function show(nextKind: string, percent: int, isMuted: bool): bool {
        if (!["volume", "microphone", "brightness"].includes(nextKind)) return false;
        value = Math.max(0, Math.min(100, percent));
        muted = nextKind !== "brightness" && isMuted;
        steps = 0;
        present(nextKind);
        // The bar's brightness reading polls; catch up with the key at once.
        if (nextKind === "brightness") Brightness.refresh();
        return true;
    }
    function showKeyboard(level: int, top: int): void {
        if (!(top > 0)) return;
        step = Math.max(0, Math.min(top, level));
        steps = top;
        value = Math.round(step * 100 / top);
        muted = false;
        present("keyboard");
    }
    // A kernel platform profile name (quiet, balanced, performance...).
    function showProfile(name: string): void {
        const key = Performance.keyFor(name);
        if (!key || Performance.justSet(key)) return;
        profile = key;
        muted = false;
        present("profile");
    }
    Timer { id: hide; interval: root.timeout; onTriggered: root.visible = false }
    Process {
        id: fnKeys
        command: ["/usr/bin/setpriv", "--pdeathsig", "TERM", "/usr/bin/python3", "-u", Quickshell.shellPath("scripts/fn-keys.py")]
        running: true
        stdout: SplitParser {
            onRead: line => {
                const words = line.trim().split(" ");
                if (words[0] === "keyboard") root.showKeyboard(Number(words[1]), Number(words[2]));
                else if (words[0] === "profile") root.showProfile(words[1] || "");
            }
        }
    }
    IpcHandler {
        target: "osd"
        // Not "show": `qs ipc call osd show` would parse as the ipc show subcommand.
        function display(kind: string, percent: int, muted: bool): bool { return root.show(kind, percent, muted); }
        // What fn-keys.py would report: a keyboard level out of `top`, or a platform profile.
        function keyboard(level: int, top: int): void { root.showKeyboard(level, top); }
        function profile(name: string): void { root.showProfile(name); }
        function inspect(): string {
            return JSON.stringify({visible: root.visible, kind: root.kind, value: root.value, muted: root.muted,
                steps: root.steps, step: root.step, profile: root.profile, icon: root.icon, text: root.text,
                serial: root.serial, timeout: root.timeout, fnKeys: fnKeys.running});
        }
    }
}
