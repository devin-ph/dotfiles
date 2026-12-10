pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "Palette.js" as Palette

// The wallpaper picker's model (ADR-0005): every wallpaper of the library, newest first, with its
// thumbnail and colours (`wallpaper-library list --json`). The list is kept between openings:
// opening shows it at once and asks the library what changed, which reads only the folder's
// entries (a new or changed file is checked once, a removed one dropped). What a wallpaper still
// lacks is made in the background (`wallpaper-library thumbnails --progress`) and appears as it
// lands. The selected wallpaper fills the screen behind the filmstrip once the selection has
// rested on it briefly (`backdrop`), and the bar is drawn over it in the palette it would give the
// theme: the updater's preview of it (`wallpaper-library preview`, no update lock), made one at a
// time for the backdrop and kept while the UI host runs; the desktop's own wallpaper needs none.
// Picking runs a normal theme request (`wallpaper-library apply`); a pick made while one is running
// waits for it, and only the newest waiting pick runs next, so picking quickly ends on the last
// pick. Trashing moves a wallpaper to the Trash (`wallpaper-library trash`), one at a time; the
// desktop's own wallpaper only when asked twice (`confirming`, a dialog in PickerWindow), and the
// next wallpaper is then applied in its place.
// PickerView draws it in PickerWindow (layer q0-picker). The `picker` IPC target: toggle, open,
// close, select(path), pick(path), trash(path), search(query), inspect.
Singleton {
    id: root
    readonly property string library: Quickshell.env("Q0_WALLPAPER_LIBRARY")
        || Quickshell.env("HOME") + "/.local/bin/kroma"
    property bool visible: false
    // The exit is playing: the window gives up the keyboard at once and unmaps when it ends.
    property bool closing: false
    readonly property bool shown: visible && !closing
    property var items: []           // [{name, path, thumbnail}], newest first
    property string listed: ""        // the listing's paths and thumbnails, to tell a change
    property string query: ""
    readonly property var results: filter(items, query)
    // The wallpaper the desktop shows (theme state), kept current by watching its file.
    property string current: ""
    property string error: ""
    property bool loading: false
    // Per wallpaper as it lands, keyed by its thumbnail's path (which carries the file's path, size
    // and modification time): true once the thumbnail exists; its colours [[hex, share]], swatches,
    // and polarity ("light" | "dark").
    property var ready: ({})
    property var colours: ({})
    property var swatches: ({})
    property var polarities: ({})
    property int revision: 0
    property bool generating: false
    // The selection, by path so it survives a new listing; its index in `results`.
    property string selectedPath: ""
    readonly property int selected: results.findIndex(item => item.path === selectedPath)
    // The wallpaper that fills the screen behind the filmstrip: the desktop's while closed, so
    // opening starts from what the desktop shows.
    property string backdrop: ""
    onCurrentChanged: if (!visible) backdrop = current
    onBackdropChanged: nextPreview()
    // Palette previews, keyed by thumbnail path like the rest: {colors} (Palette.colors) or {error}.
    property var palettes: ({})
    property int paletteRevision: 0
    property string previewing: ""    // the thumbnail path of the preview being made
    // Theme requests: the running one and the newest pick waiting for it.
    property string applying: ""
    property string pending: ""
    property string lastPick: ""
    property string lastApplied: ""
    property int lastExit: 0
    property int picks: 0
    property int requests: 0
    // Trashing: the desktop's wallpaper waiting for its second ask, the one being moved, those
    // waiting for it, and why the last one failed (until the selection moves).
    property string confirming: ""
    property string trashing: ""
    property var trashQueue: []
    property string trashError: ""
    property int trashed: 0
    property bool relist: false       // a listing started before a trash: list again after it
    property bool awaitingCurrent: false

    // Match by exact path first, then by basename (handles symlinked wallpapers whose listed path
    // is canonicalized).
    function matchIndex(list: var, path: string): int {
        if (!path || !path.length) return -1;
        const exact = list.findIndex(item => item.path === path);
        if (exact >= 0) return exact;
        const base = path.split("/").pop();
        return base ? list.findIndex(item => item.name === base) : -1;
    }

    // Every word typed is in the name; the order stays newest first.
    function filter(list: var, text: string): var {
        const words = text.toLowerCase().split(/\s+/).filter(word => word.length);
        if (!words.length) return list;
        return list.filter(item => {
            const name = item.name.toLowerCase();
            return words.every(word => name.includes(word));
        });
    }
    // A selection the results lost goes to the first; the first listing selects the desktop's
    // wallpaper.
    onResultsChanged: {
        if (results.some(item => item.path === selectedPath)) return;
        const at = selectedPath.length ? -1 : matchIndex(results, applying.length ? applying : current);
        selectedPath = results.length ? results[Math.max(0, at)].path : "";
    }
    function select(index: int): void {
        awaitingCurrent = false;
        if (results.length) selectedPath = results[Math.max(0, Math.min(results.length - 1, index))].path;
    }
    function move(step: int): void { select(selected + step); }
    onSelectedPathChanged: {
        confirming = "";
        trashError = "";
        if (selectedPath.length) dwell.restart();
    }
    onQueryChanged: confirming = ""
    function isReady(item: var, revision: int): bool { return revision >= 0 && !!item && ready[item.thumbnail] === true; }
    function coloursOf(item: var, revision: int): var { return revision >= 0 && !!item && colours[item.thumbnail] || []; }
    // Up to 5 granulation ink pigment drops for a wallpaper (swatches -> preview -> current theme -> colours).
    function swatchesOf(item: var, revision: int): var {
        if (revision < 0 || !item) return [];
        const thumb = item.thumbnail;
        if (swatches[thumb] && swatches[thumb].length) return swatches[thumb].slice(0, 5);
        const preview = palettes[thumb];
        if (preview && preview.colors && preview.colors.swatches && preview.colors.swatches.length)
            return preview.colors.swatches.slice(0, 5);
        if (item.path === current && Theme.loaded && Theme.swatches && Theme.swatches.length)
            return Theme.swatches.slice(0, 5);
        const cols = colours[thumb];
        if (cols && cols.length) return cols.slice(0, 5).map(c => c[0]);
        return [];
    }
    // Polarity ("light" | "dark") for a wallpaper (metadata -> preview -> current theme -> OKLab L estimate).
    function polarityOf(item: var, revision: int): string {
        if (revision < 0 || !item) return "dark";
        const thumb = item.thumbnail;
        if (polarities[thumb] === "light" || polarities[thumb] === "dark") return polarities[thumb];
        const preview = palettes[thumb];
        if (preview && preview.colors && preview.colors.polarity) return preview.colors.polarity;
        if (item.path === current && Theme.loaded) return Theme.polarity;
        const cols = colours[thumb];
        if (cols && cols.length) {
            let sumL = 0, sumW = 0;
            for (const entry of cols) {
                try {
                    const L = Palette.oklab(Palette.color(entry[0]))[0];
                    const w = Number(entry[1]) || 0.1;
                    sumL += L * w;
                    sumW += w;
                } catch (e) {}
            }
            if (sumW > 0) return (sumL / sumW) >= 0.54 ? "light" : "dark";
        }
        return "dark";
    }
    // A wallpaper's thumbnail as a file URL, once it exists (the backdrop's stand-in).
    function standIn(path: string, revision: int): string {
        const item = path.length ? items.find(entry => entry.path === path) : null;
        return isReady(item, revision) ? "file://" + item.thumbnail.split("/").map(encodeURIComponent).join("/") : "";
    }
    // The palette a wallpaper would give the theme (Palette.colors), null until its preview lands.
    function paletteOf(path: string, revision: int): var {
        const item = revision >= 0 && path.length ? items.find(entry => entry.path === path) : null;
        const preview = item ? palettes[item.thumbnail] : null;
        if (preview && preview.colors) return preview.colors;
        return path.length && path === current && Theme.loaded ? Theme.to : null;
    }
    function nextPreview(): void {
        if (previewProcess.running || !visible) return;
        // Prioritize the active backdrop, then pre-warm adjacent neighbors (+/-1, +/-2) so
        // stepping through the filmstrip renders BarPreview instantaneously.
        const candidates = [];
        if (backdrop.length && backdrop !== current) {
            const active = items.find(entry => entry.path === backdrop);
            if (active) candidates.push(active);
        }
        if (selected >= 0 && results.length) {
            for (const offset of [1, -1, 2, -2]) {
                const idx = selected + offset;
                if (idx >= 0 && idx < results.length) {
                    const neighbor = results[idx];
                    if (neighbor && neighbor.path !== current) candidates.push(neighbor);
                }
            }
        }
        const item = candidates.find(entry => !palettes[entry.thumbnail]);
        if (!item) return;
        previewing = item.thumbnail;
        // --json: a failure still prints JSON, with the library's reason in `error`.
        previewProcess.command = [library, "library", "preview", item.path, "--json"];
        previewProcess.running = true;
    }
    function previewed(text: string, code: int): void {
        let value;
        try {
            const data = JSON.parse(text);
            if (code !== 0 || !data.palette) throw new Error(data.error || "preview failed");
            value = {colors: Palette.colors(Palette.read(JSON.stringify(data.palette)))};
        } catch (e) {
            value = {error: String(e.message || e)};
        }
        palettes[previewing] = value;
        previewing = "";
        paletteRevision++;
        nextPreview();
    }

    function open(): void {
        query = "";
        closing = false;
        currentFile.reload();
        const fresh = currentFile.text().trim();
        if (fresh.length) current = fresh;
        const active = applying.length ? applying : current;
        const at = matchIndex(items, active);
        awaitingCurrent = at < 0;
        selectedPath = at >= 0 ? items[at].path : items.length ? items[0].path : "";
        // Set backdrop before mapping the window so the first frame never shows a stale image.
        backdrop = selectedPath || active;
        dwell.stop();
        visible = true;
        refresh();
        Qt.callLater(nextPreview);
    }
    function close(): void { if (visible) { closing = true; confirming = ""; } }
    // Unmapped first, so the end of `closing` reads as an exit that finished, not a reopening.
    function closed(): void { if (closing) { visible = false; closing = false; backdrop = applying.length ? applying : current; } }
    function toggle(): void { if (shown) close(); else open(); }
    function refresh(): void {
        if (!listProcess.running) { loading = true; listProcess.running = true; }
    }
    function accept(text: string): void {
        loading = false;
        let data;
        try { data = JSON.parse(text); }
        catch (e) { error = "The wallpaper library did not answer"; return; }
        if (data.complete === false) { error = data.error || "The wallpaper library failed"; return; }
        const list = data.items || [];
        if (typeof data.current === "string" && data.current.trim().length) {
            const matched = matchIndex(list, data.current.trim());
            current = matched >= 0 ? list[matched].path : data.current.trim();
        }
        const nextReady = {}, nextColours = {}, nextSwatches = {}, nextPolarities = {};
        let missing = false;
        for (const item of list) {
            const key = item.thumbnail;
            if (item.ready || ready[key]) nextReady[key] = true;
            if (item.colours || colours[key]) nextColours[key] = item.colours || colours[key];
            if (item.swatches || swatches[key]) nextSwatches[key] = item.swatches || swatches[key];
            if (item.polarity || polarities[key]) nextPolarities[key] = item.polarity || polarities[key];
            missing = missing || !nextReady[key] || !nextColours[key];
        }
        ready = nextReady;
        colours = nextColours;
        swatches = nextSwatches;
        polarities = nextPolarities;
        revision++;
        // Only a list that changed is handed to the filmstrip, which rebuilds on a new model.
        const signature = list.map(item => item.path + "\t" + item.thumbnail).join("\n");
        if (signature !== listed) {
            listed = signature;
            items = list.map(item => ({name: item.name, path: item.path, thumbnail: item.thumbnail}));
        }
        if (awaitingCurrent && visible && !query.length) {
            awaitingCurrent = false;
            const at = matchIndex(results, applying.length ? applying : current);
            if (at >= 0) {
                selectedPath = results[at].path;
                backdrop = selectedPath;
            }
        }
        error = list.length ? "" : "No wallpapers in " + (data.root || "the library");
        if (missing && !thumbsProcess.running) { generating = true; thumbsProcess.running = true; }
        if (relist) { relist = false; Qt.callLater(refresh); }
    }
    function made(line: string): void {
        let data;
        try { data = JSON.parse(line); } catch (e) { return; }
        if (data.done) { generating = false; return; }
        if (!data.thumbnail) return;
        ready[data.thumbnail] = true;
        if (data.colours) colours[data.thumbnail] = data.colours;
        if (data.swatches) swatches[data.thumbnail] = data.swatches;
        if (data.polarity) polarities[data.thumbnail] = data.polarity;
        revision++;
    }

    // Picks: one theme request at a time; the newest waiting pick runs next.
    function pick(path: string): bool {
        if (!items.some(item => item.path === path)) return false;
        confirming = "";
        picks++;
        lastPick = path;
        if (applyProcess.running) pending = path;
        else startApply(path);
        return true;
    }
    function startApply(path: string): void {
        applying = path;
        pending = "";
        requests++;
        applyProcess.command = [library, "library", "apply", path];
        applyProcess.running = true;
    }
    function applyDone(code: int): void {
        lastExit = code;
        if (code === 0) { lastApplied = applying; current = applying; }
        applying = "";
        if (pending.length) startApply(pending);
    }

    // Trashing: the desktop's wallpaper asks first; the selection moves on to the next wallpaper,
    // which also takes the desktop's place when its wallpaper went.
    function trash(path: string): bool {
        if (!items.some(item => item.path === path) || path === trashing || trashQueue.includes(path)) return false;
        if (path === current && confirming !== path) { confirming = path; return true; }
        confirming = "";
        trashError = "";
        trashQueue = trashQueue.concat([path]);
        nextTrash();
        return true;
    }
    function nextTrash(): void {
        if (trashProcess.running || !trashQueue.length) return;
        trashing = trashQueue[0];
        trashQueue = trashQueue.slice(1);
        trashProcess.command = [library, "library", "trash", trashing, "--json"];
        trashProcess.running = true;
    }
    function trashDone(text: string, code: int): void {
        const path = trashing;
        trashing = "";
        let failure = "";
        try {
            const data = JSON.parse(text);
            if (code !== 0 || !data.complete) failure = data.error || "It could not be moved to the Trash";
        } catch (e) {
            failure = "The wallpaper library did not answer";
        }
        if (failure.length) {
            trashError = failure;
            trashQueue = [];
        } else {
            trashed++;
            const list = results.some(item => item.path === path) ? results : items;
            const at = list.findIndex(item => item.path === path);
            const next = list[at + 1] || list[at - 1] || null;
            if (selectedPath === path) selectedPath = next ? next.path : "";
            items = items.filter(item => item.path !== path);
            listed = items.map(item => item.path + "\t" + item.thumbnail).join("\n");
            relist = relist || listProcess.running;
            if (path === current && next) pick(next.path);
        }
        nextTrash();
    }

    // The backdrop follows the selection once it rests briefly, so rapid arrow-key stepping
    // skips intermediate full-res decodes while normal browsing feels instantaneous.
    Timer { id: dwell; interval: 45; onTriggered: if (root.shown) root.backdrop = root.selectedPath }
    FileView {
        id: currentFile
        path: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/kroma/current-wallpaper"
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.current = text().trim()
    }
    Process {
        id: listProcess
        command: [root.library, "library", "list", "--json"]
        stdout: StdioCollector { id: listOutput }
        stderr: StdioCollector {}
        onExited: root.accept(listOutput.text)
    }
    Process {
        id: thumbsProcess
        command: [root.library, "library", "thumbnails", "--progress", "--json"]
        stdout: SplitParser { onRead: line => root.made(line) }
        stderr: StdioCollector {}
        onExited: root.generating = false
    }
    Process {
        id: previewProcess
        stdout: StdioCollector { id: previewOutput }
        stderr: StdioCollector {}
        onExited: code => root.previewed(previewOutput.text, code)
    }
    Process {
        id: trashProcess
        stdout: StdioCollector { id: trashOutput }
        stderr: StdioCollector {}
        onExited: code => root.trashDone(trashOutput.text, code)
    }
    Process {
        id: applyProcess
        stdout: StdioCollector {}
        stderr: StdioCollector {}
        onExited: code => root.applyDone(code)
    }

    IpcHandler {
        target: "picker"
        function toggle(): void { root.toggle(); }
        function open(): void { root.open(); }
        function close(): void { root.close(); }
        // As if that wallpaper was clicked once: selected, and filling the screen once it rests.
        function select(path: string): bool {
            const at = root.results.findIndex(item => item.path === path);
            if (at < 0) return false;
            root.select(at);
            return true;
        }
        // As if the selected wallpaper was clicked again: a theme request for it.
        function pick(path: string): bool { return root.pick(path); }
        // As if Delete was pressed on that wallpaper: the desktop's own needs a second call.
        function trash(path: string): bool { return root.trash(path); }
        // What the strip shows for a filter (it also becomes the picker's filter): file names.
        function search(query: string): string {
            root.query = query;
            return JSON.stringify(root.results.map(item => item.name));
        }
        function inspect(): string {
            const at = root.selected >= 0 ? root.results[root.selected] : null;
            const backdrop = root.items.find(item => item.path === root.backdrop);
            const preview = backdrop ? root.palettes[backdrop.thumbnail] || null : null;
            return JSON.stringify({visible: root.visible, closing: root.closing, loading: root.loading, error: root.error,
                count: root.items.length, results: root.results.length, query: root.query, current: root.current,
                selected: root.selected, selectedPath: root.selectedPath, backdrop: root.backdrop,
                colours: at ? root.colours[at.thumbnail] || null : null,
                thumbnails: {ready: Object.keys(root.ready).length, generating: root.generating},
                palette: {previews: Object.keys(root.palettes).length, previewing: root.previewing.length > 0,
                    backdrop: root.backdrop === root.current ? "theme" : !preview ? "none" : preview.error || "ready"},
                applying: root.applying, pending: root.pending, lastPick: root.lastPick,
                lastApplied: root.lastApplied, lastExit: root.lastExit, picks: root.picks, requests: root.requests,
                trash: {confirming: root.confirming, trashing: root.trashing, waiting: root.trashQueue.length,
                    trashed: root.trashed, error: root.trashError},
                items: root.items.slice(0, 3).map(item => item.name)});
        }
    }
}
