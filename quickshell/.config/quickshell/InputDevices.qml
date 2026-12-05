pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Key repeat, the touchpad and the mouse, for Settings' Input page. Hyprland keeps them: the page
// shows the options in force, read inside Hyprland by scripts/input-settings.lua, and what it
// changes goes into ~/.config/hypr/settings.lua, generated here, which hyprland.lua loads after
// the repo's input.lua and before local.lua, so local.lua still wins (repo docs/adr/0009).
// Hyprland reloads by itself once that file changes; the first time, or with its autoreload off,
// it is asked to. A change shows at once and holds until the reload reports it back.
// - The mouse's speed, acceleration and scrolling are Hyprland's own pointer options, so every
//   mouse has them, one plugged in later too.
// - The touchpad's on/off and speed are a device block of its own, with libinput's adaptive
//   acceleration whatever the mouse's; its tapping and scrolling are Hyprland's touchpad options.
//   A touchpad is a pointer named so; a pointer named like it (an I2C touchpad also shows up as a
//   mouse) is the same pad, not a mouse.
// Keys: Hyprland's input options as `input.` leaves them ("repeat_rate", "touchpad.tap_to_click"),
// and "touchpad:enabled", "touchpad:sensitivity" for the touchpad's block.
Singleton {
    id: root
    property bool loaded: false
    // The options in force, the pointers, and what settings.lua holds ({input, devices}).
    property var options: ({})
    property var pointers: []
    property var file: null
    property bool fileLoaded: false
    property bool autoreload: true
    // Changes not yet reported back by Hyprland.
    property var pending: ({})
    // A failed save: its reason, and the card of the change ("keyboard", "touchpad", "mouse").
    property string error: ""
    property string errorAt: ""
    readonly property string path: Quickshell.env("HOME") + "/.config/hypr/settings.lua"

    function isTouchpad(name: string): bool { return /touchpad|trackpad/i.test(name); }
    function stem(name: string): string { return name.replace(/-[^-]*$/, ""); }
    readonly property var touchpads: pointers.filter(name => isTouchpad(name))
    readonly property var mice: pointers.filter(name => !isTouchpad(name) && !touchpads.some(pad => stem(pad) === stem(name)))
    readonly property var fileDevices: file && Array.isArray(file.devices) ? file.devices : []
    readonly property var touchpadBlock: fileDevices.find(d => touchpads.includes(d.name)) || null

    // A key's value: the change in flight, else what is in force.
    function value(key: string): var {
        if (key in pending) return pending[key];
        if (key === "touchpad:enabled") return !(touchpadBlock && touchpadBlock.enabled === false);
        // Without a block of its own the touchpad moves at the pointer speed.
        if (key === "touchpad:sensitivity")
            return touchpadBlock && typeof touchpadBlock.sensitivity === "number" ? touchpadBlock.sensitivity : Number(options.sensitivity) || 0;
        return options[key];
    }
    function set(key: string, value: var): void {
        const next = Object.assign({}, pending);
        next[key] = value;
        pending = next;
        error = "";
        errorAt = key.startsWith("touchpad") ? "touchpad" : key.startsWith("repeat") ? "keyboard" : "mouse";
        debounce.restart();
    }

    // settings.lua: what it sets, then the changes, each touchpad's block written in full.
    function lua(value: var): string {
        if (typeof value === "boolean") return value ? "true" : "false";
        if (typeof value === "number") return isFinite(value) ? String(Math.round(value * 1000) / 1000) : "0";
        // Device names and profile names: plain text, where JSON's quoting is Lua's.
        return JSON.stringify(String(value));
    }
    function table(object: var, indent: string): string {
        return Object.keys(object).sort().map(key => {
            const item = object[key];
            return indent + key + " = " + (typeof item === "object" ? "{\n" + table(item, indent + "    ") + indent + "}" : lua(item)) + ",\n";
        }).join("");
    }
    function compose(): string {
        const input = JSON.parse(JSON.stringify(file && file.input && typeof file.input === "object" ? file.input : {}));
        for (const key in pending) {
            if (key.startsWith("touchpad:")) continue;
            const parts = key.split(".");
            let at = input;
            for (const part of parts.slice(0, -1)) at = at[part] = typeof at[part] === "object" ? at[part] : {};
            at[parts[parts.length - 1]] = pending[key];
        }
        const blocks = fileDevices.filter(d => typeof d.name === "string" && !touchpads.includes(d.name));
        for (const name of touchpads)
            blocks.push(Object.assign({}, fileDevices.find(d => d.name === name) || {}, {
                name: name,
                enabled: value("touchpad:enabled"),
                sensitivity: value("touchpad:sensitivity"),
                accel_profile: "adaptive"
            }));
        return "-- Settings' Input page writes this file each time one of its settings changes, so an edit here\n"
            + "-- is lost. Hyprland loads it after the repo's input.lua and before local.lua, which is where this\n"
            + "-- machine's own settings go.\n\n"
            + "hl.config({\n    input = {\n" + table(input, "        ") + "    },\n})\n"
            + blocks.map(block => "\nhl.device({ " + ["name"].concat(Object.keys(block).filter(k => k !== "name").sort())
                .map(key => key + " = " + lua(block[key])).join(", ") + " })\n").join("");
    }

    // Writing: once the changes settle, then the reload, then a read that reports them back.
    property bool applying: false
    Timer {
        id: debounce
        interval: 400
        onTriggered: {
            root.applying = true;
            writer.setText(root.compose());
        }
    }
    FileView {
        id: writer
        path: root.path
        preload: false
        printErrors: false
        atomicWrites: true
        onSaved: {
            if (!root.fileLoaded || !root.autoreload) reloader.running = true;
            settle.restart();
        }
        onSaveFailed: {
            root.applying = false;
            root.pending = ({});
            root.error = "Could not save the change";
        }
    }
    Process { id: reloader; command: ["hyprctl", "reload", "config-only"] }
    // No reload reported (the file was the same): read anyway.
    Timer { id: settle; interval: 2000; onTriggered: { root.applying = false; root.read(); } }
    Connections {
        target: Hyprland
        function onRawEvent(event: var): void {
            if (event.name !== "configreloaded") return;
            root.reloads++;
            root.applying = false;
            settle.stop();
            root.read();
        }
    }

    // Reading. A read started before the last reload says nothing about the changes it applied.
    property int reloads: 0
    property int readFrom: 0
    property bool again: false
    function read(): void {
        if (reader.running) { again = true; return; }
        readFrom = reloads;
        reader.running = true;
    }
    function take(text: string): void {
        let data;
        try { data = JSON.parse(text); } catch (e) { return; }
        options = data.options || {};
        pointers = Array.isArray(data.pointers) ? data.pointers : [];
        file = data.file || null;
        fileLoaded = data.loaded === true;
        autoreload = data.autoreload !== false;
        loaded = true;
        if (readFrom === reloads && !applying && !debounce.running) pending = ({});
    }
    Process {
        id: reader
        command: ["hyprctl", "repl", "return dofile(" + JSON.stringify(Quickshell.shellPath("scripts/input-settings.lua")) + ")"]
        stdout: StdioCollector { onStreamFinished: root.take(text) }
        onExited: if (root.again) { root.again = false; root.read(); }
    }

    // The `input` IPC target, for checks: inspect, read, set(key, value as JSON).
    IpcHandler {
        target: "input"
        function inspect(): string {
            return JSON.stringify({loaded: root.loaded, options: root.options, touchpads: root.touchpads, mice: root.mice,
                touchpad: {enabled: root.value("touchpad:enabled"), sensitivity: root.value("touchpad:sensitivity")},
                file: root.file, fileLoaded: root.fileLoaded, pending: root.pending, applying: root.applying, error: root.error});
        }
        function read(): void { root.read(); }
        function set(key: string, value: string): void { root.set(key, JSON.parse(value)); }
    }
}
