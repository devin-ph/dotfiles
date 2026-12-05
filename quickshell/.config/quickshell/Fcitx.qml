pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The input method fcitx5 types with, for the bar: a language's input method (Vietnamese through
// Ngó Sen or Unikey) or a plain keyboard layout. fcitx5 announces no change on D-Bus, so one
// long-lived reader asks fcitx5-remote twice a second and reports only a change, with the input
// method's language and name from its .conf. The fcitx5 config keeps ShareInputState at its
// default (No): each window has its own state, and the bar follows the focused window's.
Singleton {
    id: root
    // fcitx5 running: 1 while the group's first input method types, 2 while another does.
    property int state: 0
    property string name: ""
    // From the input method's .conf: its language code (vi) and its own name (Ngó Sen).
    property string language: ""
    property string title: ""
    readonly property bool available: state > 0
    // Read from the input method, not from the state: the group's first input method need not be
    // the keyboard (with Ngó Sen first, Vietnamese types at state 1).
    readonly property bool active: available && name !== "" && !name.startsWith("keyboard-")
    readonly property string layout: name.startsWith("keyboard-") ? name.slice(9) : "us"
    // A short code for the bar and a name for its hint.
    readonly property string code: active ? (language || name).slice(0, 2).toUpperCase()
        : (({us: "EN", gb: "EN"})[layout] || layout.toUpperCase().slice(0, 2) || "EN")
    readonly property string label: active ? [({vi: "Vietnamese"})[language], title || name].filter(Boolean).join(" · ")
        : "English · " + layout.toUpperCase()
    // now: "<state> <name>". describe: that, then the input method's language and name from its
    // .conf (both empty without one), looked up only on a change.
    readonly property string helpers: 'now() { echo "$(fcitx5-remote 2>/dev/null || echo 0) $(fcitx5-remote -n 2>/dev/null)"; }; '
        + 'describe() { f="/usr/share/fcitx5/inputmethod/${1#* }.conf"; '
        + 'echo "$1 $(sed -n "s/^LangCode=//p" "$f" 2>/dev/null) $(sed -n "s/^Name=//p" "$f" 2>/dev/null)"; }; '
    function read(line: string): void {
        const parts = line.split(" ");
        root.state = Number(parts[0]) || 0;
        root.name = parts[1] || "";
        root.language = parts[2] || "";
        root.title = parts.slice(3).join(" ").trim();
    }
    // Switches, then reports the new state at once rather than at the reader's next look.
    function toggle(): void {
        if (available && !toggler.running) toggler.running = true;
    }
    function configure(): void { Quickshell.execDetached(["fcitx5-configtool"]); }
    // The input methods of fcitx5's first group, by their names (Ngó Sen, English (US)), for
    // Settings' Input page: read when asked, as only fcitx5's own settings change them.
    property var methods: []
    function readMethods(): void { if (!methodReader.running) methodReader.running = true; }
    Process {
        id: methodReader
        command: ["sh", "-c", 'awk \'/^\\[Groups\\/0\\/Items\\/[0-9]+\\]/ { item = 1; next } /^\\[/ { item = 0 } '
            + 'item && sub(/^Name=/, "")\' "${XDG_CONFIG_HOME:-$HOME/.config}/fcitx5/profile" 2>/dev/null | while read -r im; do '
            + 'case $im in keyboard-*) name=$(awk -v l="${im#keyboard-}" \'/^! / { s = $2; next } s == "layout" && $1 == l '
            + '{ sub(/^ *[^ ]+ +/, ""); print; exit }\' /usr/share/X11/xkb/rules/evdev.lst 2>/dev/null) ;; '
            + '*) name=$(sed -n "s/^Name=//p" "/usr/share/fcitx5/inputmethod/$im.conf" 2>/dev/null) ;; esac; '
            + 'echo "${name:-$im}"; done']
        stdout: StdioCollector {
            onStreamFinished: {
                const names = text.split("\n").filter(Boolean);
                if (JSON.stringify(names) !== JSON.stringify(root.methods)) root.methods = names;
            }
        }
    }
    Process {
        id: toggler
        command: ["sh", "-c", root.helpers + 'fcitx5-remote -t; describe "$(now)"']
        stdout: SplitParser { onRead: line => root.read(line) }
    }
    Process {
        running: true
        command: ["sh", "-c", root.helpers + 'last=; while :; do s="$(now)"; [ "$s" != "$last" ] && describe "$s" && last=$s; sleep 0.5; done']
        stdout: SplitParser { onRead: line => root.read(line) }
    }
}
