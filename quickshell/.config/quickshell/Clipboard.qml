pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The clipboard history the launcher's clipboard mode lists (Launcher): cliphist's store, newest
// first. Two watchers started with the session (hypr/autostart.lua) store every text and image
// copied, up to 200 entries, except those the source marks sensitive (a password manager's);
// cliphist keeps its store on disk, so the history survives a reboot. Picking an entry copies it
// again, which also moves it to the top. Images get a thumbnail, decoded on demand into
// $XDG_RUNTIME_DIR/q0-clipboard. The list is read again each time the mode opens.
Singleton {
    id: root
    readonly property string runDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/q0-clipboard"
    // [{id, text, image, format, width, height, size}]: `text` is cliphist's one-line preview.
    property var items: []
    property bool loaded: false
    property string error: ""
    // Decoded thumbnails: id -> file URL.
    property var thumbs: ({})
    property var decoding: ({})

    Component { id: jobComponent; Job {} }
    function run(argv: var, done: var): void {
        const job = jobComponent.createObject(root, {command: argv, done: done || null});
        job.running = true;
    }
    function sh(script: string, args: var, done: var): void { run(["sh", "-c", script, "sh"].concat(args || []), done); }
    function parse(text: string): var {
        const out = [];
        for (const line of text.split("\n")) {
            const tab = line.indexOf("\t");
            const id = tab > 0 ? line.slice(0, tab) : "";
            if (!/^\d+$/.test(id)) continue;
            const preview = line.slice(tab + 1);
            const m = preview.match(/^\[\[ binary data (.+?) (\w+) (\d+)x(\d+) \]\]$/);
            out.push(m ? {id: id, text: "", image: true, size: m[1], format: m[2], width: Number(m[3]), height: Number(m[4])}
                       : {id: id, text: preview, image: false});
        }
        return out;
    }
    function refresh(): void {
        run(["cliphist", "list"], (code, out, err) => {
            loaded = true;
            if (code !== 0) { items = []; error = err.trim() || "cliphist is not installed"; return; }
            error = "";
            items = parse(out);
        });
    }
    function mime(item: var): string {
        const format = String(item.format || "").toLowerCase();
        return format === "jpg" ? "image/jpeg" : "image/" + format;
    }
    // Copy an entry again; wl-copy stays behind to serve it, so its streams are closed.
    function copy(item: var): void {
        if (!item || !/^\d+$/.test(item.id)) return;
        sh(item.image ? 'cliphist decode "$1" | wl-copy --type "$2" >/dev/null 2>&1'
                      : 'cliphist decode "$1" | wl-copy >/dev/null 2>&1', [item.id, item.image ? mime(item) : ""]);
    }
    function remove(item: var): void {
        if (!item || !/^\d+$/.test(item.id)) return;
        items = items.filter(other => other.id !== item.id);
        sh('printf "%s\\t\\n" "$1" | cliphist delete; rm -f "$2/$1".*', [item.id, runDir], () => refresh());
    }
    function wipe(done: var): void {
        items = [];
        // The thumbnails' files go with it.
        thumbs = {};
        sh('cliphist wipe && rm -rf "$1"', [runDir], code => { refresh(); if (done) done(code === 0); });
    }
    // Decode an image entry's thumbnail (once); `thumbs` gets its file when it lands.
    function request(item: var): void {
        if (!item || !item.image || thumbs[item.id] || decoding[item.id] || !/^\d+$/.test(item.id)) return;
        decoding[item.id] = true;
        const path = runDir + "/" + item.id + "." + String(item.format).toLowerCase().replace(/[^a-z0-9]/g, "");
        sh('mkdir -p -m 0700 "$1" && cliphist decode "$2" > "$3"', [runDir, item.id, path], code => {
            delete decoding[item.id];
            if (code !== 0) return;
            const next = Object.assign({}, thumbs);
            next[item.id] = "file://" + path;
            thumbs = next;
        });
    }
}
