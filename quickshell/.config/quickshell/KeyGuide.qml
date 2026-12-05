pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The Key guide's model (GLOSSARY: Key guide). Every key bind Hyprland holds, read live from
// `hyprctl binds -j` each time the guide opens, so it never drifts from hypr/keybinds.lua. A
// bind's description reads "Group: what it does" (keybinds.lua writes it); the groups are Launch,
// Windows, Workspaces, Capture & recording and System, in that order, and a bind without one of
// them goes under System; one with no description at all (the power button, the lid) is left out. Binds with the same group, modifiers and description make one row with
// all their keys (H J K L, 1…0). The filter keeps the rows whose description or keys hold every
// typed word; a group left empty hides. KeyGuideView draws it in KeyGuideWindow (layer
// q0-keyguide). The `keyguide` IPC target: toggle, open, close, search(query), inspect.
Singleton {
    id: root
    property bool visible: false
    property string query: ""
    // [{group, text, mods: [names], keys: [labels], words}]
    property var rows: []
    property string error: ""
    readonly property var groupNames: ["Launch", "Windows", "Workspaces", "Capture & recording", "System"]
    // [{name, rows}], only groups with a row left after the filter.
    readonly property var groups: filter(rows, query)
    readonly property var modifiers: [[64, "Super"], [4, "Ctrl"], [8, "Alt"], [1, "Shift"]]
    readonly property var keyNames: ({
        "Escape": "Esc", "Return": "Enter", "space": "Space", "period": ".", "comma": ",", "slash": "/", "grave": "`",
        "minus": "-", "equal": "=", "mouse:272": "Left button", "mouse:273": "Right button", "mouse:274": "Middle button",
        "mouse_down": "Scroll down", "mouse_up": "Scroll up",
        "XF86AudioRaiseVolume": "Volume +", "XF86AudioLowerVolume": "Volume −", "XF86AudioMute": "Mute",
        "XF86AudioMicMute": "Mic mute", "XF86MonBrightnessUp": "Brightness +", "XF86MonBrightnessDown": "Brightness −",
        "XF86AudioPlay": "Play", "XF86AudioPause": "Pause", "XF86AudioNext": "Next", "XF86AudioPrev": "Previous"
    })
    function keyLabel(key: string): string {
        if (keyNames[key]) return keyNames[key];
        if (key.startsWith("XF86")) return key.slice(4).replace(/([a-z])([A-Z])/g, "$1 $2");
        return key.length === 1 ? key.toUpperCase() : key;
    }
    function parse(binds: var): var {
        const merged = new Map();
        for (const bind of binds) {
            const description = String(bind.description || "");
            // The power button and the lid: not keys.
            if (!description) continue;
            const colon = description.indexOf(": ");
            let group = colon > 0 ? description.slice(0, colon) : "";
            let text = colon > 0 ? description.slice(colon + 2) : description;
            if (!groupNames.includes(group)) { group = "System"; text = description; }
            const mods = modifiers.filter(([bit]) => bind.modmask & bit).map(([, name]) => name);
            const id = [group, bind.modmask, text].join("\u0001");
            if (!merged.has(id)) merged.set(id, {group: group, text: text, mods: mods, keys: []});
            const label = keyLabel(String(bind.key || ""));
            const row = merged.get(id);
            if (!row.keys.includes(label)) row.keys.push(label);
        }
        return Array.from(merged.values()).map(row => {
            // The ten workspace digits read as one key.
            if (row.keys.join("") === "1234567890") row.keys = ["1…0"];
            return Object.assign(row, {words: [row.text].concat(row.mods, row.keys).join(" ").toLowerCase()});
        });
    }
    function filter(list: var, text: string): var {
        const words = text.toLowerCase().split(/\s+/).filter(word => word.length);
        const kept = list.filter(row => words.every(word => row.words.includes(word)));
        return groupNames.map(name => ({name: name, rows: kept.filter(row => row.group === name)}))
            .filter(group => group.rows.length);
    }
    function load(): void { if (!reader.running) reader.running = true; }
    function open(): void { query = ""; load(); visible = true; }
    function close(): void { visible = false; }
    function toggle(): void { if (visible) close(); else open(); }
    Process {
        id: reader
        command: ["hyprctl", "binds", "-j"]
        stdout: StdioCollector { id: out }
        onExited: code => {
            try {
                if (code !== 0) throw new Error("hyprctl binds exited with " + code);
                root.rows = root.parse(JSON.parse(out.text));
                root.error = "";
            } catch (e) {
                root.rows = [];
                root.error = "Could not read the key binds: " + String(e.message || e);
            }
        }
    }
    IpcHandler {
        target: "keyguide"
        function toggle(): void { root.toggle(); }
        function open(): void { root.open(); }
        function close(): void { root.close(); }
        // The groups and rows the filter leaves (it also becomes the guide's filter).
        function search(query: string): string {
            root.query = query;
            return JSON.stringify(root.groups.map(g => ({name: g.name, rows: g.rows.map(r => ({text: r.text, mods: r.mods, keys: r.keys}))})));
        }
        function inspect(): string {
            return JSON.stringify({visible: root.visible, query: root.query, error: root.error, rows: root.rows.length,
                groups: root.groups.map(g => ({name: g.name, rows: g.rows.length}))});
        }
    }
}
