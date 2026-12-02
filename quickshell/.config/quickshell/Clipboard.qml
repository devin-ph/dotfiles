pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The clipboard history the launcher's clipboard mode lists (Launcher): pinned entries, then
// cliphist's store, newest first. Two watchers started with the session (hypr/autostart.lua)
// store every text and image copied, up to 200 entries, except those the source marks sensitive
// (a password manager's); cliphist keeps its store on disk, so the history survives a reboot.
// Picking an entry copies it again, which also moves it to the top. Images get a thumbnail,
// decoded on demand into $XDG_RUNTIME_DIR/q0-clipboard. The list is read again each time the
// mode opens.
// cliphist has no pins, so a pinned entry is kept beside it with its content (the state dir's
// clipboard-pins.json, images in clipboard-pins/): it outlives the 200 limit and a wipe, and
// its copy in the history is not listed twice.
Singleton {
    id: root
    readonly property string runDir: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/q0-clipboard"
    readonly property string pinDir: Quickshell.statePath("clipboard-pins")
    // [{id, text, image, format, width, height, size, pinned}]: `text` is cliphist's one-line
    // preview; a pinned entry's id is "pin:<n>" ("pin:<file>" for an image, which keeps its
    // thumbnail when other pins come and go).
    readonly property var items: pinnedItems.concat(history.filter(item => !(pinKeys.includes(key(item)) && same[item.id] !== false)))
    property var history: []
    // [{key, sum, text, preview} | {key, sum, image: true, file, format, width, height, size}],
    // newest pin first; `sum` is the content's md5.
    property var pins: []
    readonly property var pinKeys: pins.map(pin => pin.key)
    readonly property var pinnedItems: pins.map((pin, index) => pin.image
        ? {id: "pin:" + pin.file, image: true, pinned: true, format: pin.format, width: pin.width, height: pin.height, size: pin.size, file: pin.file, pinKey: pin.key}
        : {id: "pin:" + index, image: false, pinned: true, text: pin.preview, full: pin.text, pinKey: pin.key})
    // History ids whose preview matches a pin: true once their content is found to be the pin's,
    // false when it differs (cliphist cuts long previews, and an image's is only its size). Until
    // checked, such an entry is taken for the pin's copy and left out.
    property var same: ({})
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
    // What a history entry must share with a pin to be its copy, before the content is compared:
    // cliphist's preview line.
    function key(item: var): string {
        return item.image ? "image " + item.format + " " + item.width + "x" + item.height + " " + item.size : "text " + item.text;
    }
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
            if (code !== 0) { history = []; error = err.trim() || "cliphist is not installed"; return; }
            error = "";
            history = parse(out);
            check();
        });
    }
    // Compares the content of each unchecked history entry whose preview matches a pin.
    function check(): void {
        for (const item of history) {
            if (same[item.id] !== undefined || !pinKeys.includes(key(item))) continue;
            const id = item.id, k = key(item);
            same[id] = true;
            sh('cliphist decode "$1" | md5sum', [id], (code, out) => {
                const sum = out.split(" ")[0];
                const next = Object.assign({}, same);
                next[id] = code !== 0 || pins.some(pin => pin.key === k && (!pin.sum || pin.sum === sum));
                same = next;
            });
        }
    }
    function extension(item: var): string { return String(item.format).toLowerCase().replace(/[^a-z0-9]/g, ""); }
    function mime(item: var): string {
        const format = String(item.format || "").toLowerCase();
        return format === "jpg" ? "image/jpeg" : "image/" + format;
    }
    // Copy an entry again; wl-copy stays behind to serve it, so its streams are closed.
    function copy(item: var): void {
        if (!item) return;
        if (item.pinned) {
            if (item.image) sh('wl-copy --type "$2" < "$1" >/dev/null 2>&1', [item.file, mime(item)]);
            else sh('printf %s "$1" | wl-copy >/dev/null 2>&1', [item.full]);
            return;
        }
        if (!/^\d+$/.test(item.id)) return;
        sh(item.image ? 'cliphist decode "$1" | wl-copy --type "$2" >/dev/null 2>&1'
                      : 'cliphist decode "$1" | wl-copy >/dev/null 2>&1', [item.id, item.image ? mime(item) : ""]);
    }
    function remove(item: var): void {
        if (!item) return;
        if (item.pinned) { unpin(item); return; }
        if (!/^\d+$/.test(item.id)) return;
        history = history.filter(other => other.id !== item.id);
        sh('printf "%s\\t\\n" "$1" | cliphist delete; rm -f "$2/$1".*', [item.id, runDir], () => refresh());
    }
    function togglePin(item: var): void {
        if (!item) return;
        if (item.pinned) unpin(item); else pin(item);
    }
    // A pin takes the entry's whole content from cliphist: the full text, or the image as a file.
    function pin(item: var): void {
        if (!/^\d+$/.test(item.id) || pinKeys.includes(key(item))) return;
        if (item.image) {
            const file = pinDir + "/" + Date.now() + "." + extension(item);
            sh('mkdir -p "$1" && cliphist decode "$2" > "$3" && md5sum < "$3"', [pinDir, item.id, file], (code, out) => {
                if (code !== 0) return;
                save([{key: key(item), sum: out.split(" ")[0], image: true, file: file, format: item.format, width: item.width, height: item.height, size: item.size}].concat(pins));
            });
        } else {
            sh('cliphist decode "$1" | md5sum', [item.id], (code, sum) => {
                if (code !== 0) return;
                run(["cliphist", "decode", item.id], (code, out) => {
                    if (code !== 0) return;
                    save([{key: key(item), sum: sum.split(" ")[0], text: out, preview: item.text}].concat(pins));
                });
            });
        }
    }
    function unpin(item: var): void {
        const pin = pins.find(p => p.key === item.pinKey);
        if (!pin) return;
        save(pins.filter(p => p !== pin));
        if (pin.image) sh('rm -f -- "$1"', [pin.file]);
    }
    function save(next: var): void {
        pins = next;
        pinStore.setText(JSON.stringify(next) + "\n");
    }
    // An image entry's thumbnail: a pin's own file, or decoded once from the history; `thumbs`
    // gets its file when it lands.
    function request(item: var): void {
        if (!item || !item.image || thumbs[item.id] || decoding[item.id]) return;
        if (item.pinned) { const next = Object.assign({}, thumbs); next[item.id] = "file://" + item.file; thumbs = next; return; }
        if (!/^\d+$/.test(item.id)) return;
        decoding[item.id] = true;
        const path = runDir + "/" + item.id + "." + extension(item);
        sh('mkdir -p -m 0700 "$1" && cliphist decode "$2" > "$3"', [runDir, item.id, path], code => {
            delete decoding[item.id];
            if (code !== 0) return;
            const next = Object.assign({}, thumbs);
            next[item.id] = "file://" + path;
            thumbs = next;
        });
    }
    // Another set of pins: every match is compared again.
    onPinsChanged: { same = {}; check(); }

    FileView {
        id: pinStore
        path: Quickshell.statePath("clipboard-pins.json")
        blockLoading: true
        printErrors: false
        atomicWrites: true
        onLoaded: {
            try {
                const data = JSON.parse(text());
                if (Array.isArray(data)) root.pins = data;
            } catch (e) {}
        }
    }
}
