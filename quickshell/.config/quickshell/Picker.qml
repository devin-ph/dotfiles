pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "Fuzzy.js" as Fuzzy
import "Palette.js" as Palette

// The wallpaper picker's model (spec: UI host; ADR-0005; ticket 14). Every wallpaper of the
// library (`wallpaper-library list --json`) with its thumbnail. Missing thumbnails are made in
// the background (`wallpaper-library thumbnails --progress`) and appear as they land, so the
// grid never waits for them. The wallpaper under the pointer (or the keyboard selection) gets a
// palette preview from the updater's preview mode (`wallpaper-library preview`, no update
// lock), one at a time and remembered while the picker runs. Picking runs a normal theme
// request (`wallpaper-library apply`); a pick made while one is running waits for it, and only
// the newest waiting pick runs next, so picking quickly ends on the last pick.
// PickerView draws it in PickerWindow (layer q0-picker). The `picker` IPC target: toggle,
// open, close, hover(path), pick(path), search(query), inspect.
Singleton {
    id: root
    readonly property string library: Quickshell.env("Q0_WALLPAPER_LIBRARY")
        || Quickshell.env("HOME") + "/.local/bin/wallpaper-library"
    property bool visible: false
    property var items: []          // [{name, path, thumbnail}]
    property string query: ""
    readonly property var shown: filter(items, query)
    property string current: ""      // the wallpaper the desktop shows (from the library listing)
    property string error: ""
    property bool loading: false
    // Thumbnails: path -> true once its file exists. readyRevision changes on every update.
    property var ready: ({})
    property int readyRevision: 0
    property int readyCount: 0
    property bool generating: false
    // Palette previews: path -> {state: "loading"|"ready"|"error", palette, error}.
    property var previews: ({})
    property int previewRevision: 0
    property string hovered: ""
    // The grid's selection (pointer or keys), an index into `shown`; its preview follows.
    property int selected: -1
    property string previewing: ""
    // Theme requests: the running one and the newest pick waiting for it.
    property string applying: ""
    property string pending: ""
    property string lastPick: ""
    property string lastApplied: ""
    property int lastExit: 0
    property int picks: 0
    property int requests: 0

    function filter(list: var, text: string): var {
        const q = text.trim();
        if (!q.length) return list;
        return list.map(item => ({item: item, score: Fuzzy.score(q, item.name)}))
            .filter(entry => entry.score >= 0)
            .sort((a, b) => b.score - a.score)
            .map(entry => entry.item);
    }
    function indexOf(path: string): int { return shown.findIndex(item => item.path === path); }
    function select(index: int): void {
        if (!shown.length) { selected = -1; return; }
        selected = Math.max(0, Math.min(shown.length - 1, index));
        hover(shown[selected].path);
    }
    onQueryChanged: select(0)
    function isReady(path: string, revision: int): bool { return revision >= 0 && ready[path] === true; }
    function previewOf(path: string, revision: int): var { return revision >= 0 && previews[path] || null; }

    function open(): void {
        query = "";
        visible = true;
        refresh();
    }
    function close(): void { visible = false; }
    function toggle(): void { if (visible) close(); else open(); }
    function refresh(): void {
        if (!listProcess.running) { loading = true; listProcess.running = true; }
    }
    function accept(text: string): void {
        loading = false;
        let data;
        try { data = JSON.parse(text); }
        catch (e) { error = "The wallpaper library did not answer"; return; }
        if (data.complete === false) { error = data.error || "The wallpaper library failed"; return; }
        const nextReady = {};
        let count = 0;
        const list = (data.items || []).map(item => {
            if (item.ready || ready[item.path]) { nextReady[item.path] = true; count++; }
            return {name: item.name, path: item.path, thumbnail: item.thumbnail};
        });
        ready = nextReady;
        readyCount = count;
        readyRevision++;
        items = list;
        current = data.current || "";
        error = list.length ? "" : "No wallpapers in " + (data.root || "the library");
        if (count < list.length && !thumbsProcess.running) { generating = true; thumbsProcess.running = true; }
        // Start on the wallpaper the desktop shows, so the first preview is the current palette.
        const at = indexOf(current);
        select(at >= 0 ? at : 0);
    }
    function thumbnailMade(line: string): void {
        let data;
        try { data = JSON.parse(line); } catch (e) { return; }
        if (data.done) { generating = false; return; }
        if (data.path && !ready[data.path]) {
            ready[data.path] = true;
            readyCount++;
            readyRevision++;
        }
    }

    // Previews: the hovered wallpaper, once it has stayed hovered briefly.
    function hover(path: string): bool {
        if (!items.some(item => item.path === path)) return false;
        hovered = path;
        // A failed preview is tried again when its wallpaper is hovered again.
        if (previews[path] && previews[path].state === "error") {
            const next = Object.assign({}, previews);
            delete next[path];
            previews = next;
            previewRevision++;
        }
        const at = indexOf(path);
        if (at >= 0) selected = at;
        previewDelay.restart();
        return true;
    }
    function nextPreview(): void {
        if (previewProcess.running || !hovered.length || previews[hovered]) return;
        previewing = hovered;
        setPreview(previewing, {state: "loading"});
        // --json: a failure still prints JSON, with the library's reason in `error`.
        previewProcess.command = [library, "preview", previewing, "--json"];
        previewProcess.running = true;
    }
    function setPreview(path: string, value: var): void {
        const next = Object.assign({}, previews);
        next[path] = value;
        previews = next;
        previewRevision++;
    }
    function previewDone(text: string, code: int): void {
        const path = previewing;
        previewing = "";
        let value;
        try {
            const data = JSON.parse(text);
            if (code !== 0 || !data.palette) throw new Error(data.error || "preview failed");
            const palette = Palette.read(JSON.stringify(data.palette));
            value = {state: "ready", palette: palette, colors: Palette.colors(palette)};
        } catch (e) {
            value = {state: "error", error: String(e.message || e)};
        }
        setPreview(path, value);
        nextPreview();
    }

    // Picks: one theme request at a time; the newest waiting pick runs next.
    function pick(path: string): bool {
        if (!items.some(item => item.path === path)) return false;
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
        applyProcess.command = [library, "apply", path];
        applyProcess.running = true;
    }
    function applyDone(code: int): void {
        lastExit = code;
        if (code === 0) { lastApplied = applying; current = applying; }
        applying = "";
        if (pending.length) startApply(pending);
    }

    function hex(c: color): string { return String(c); }
    function previewReport(path: string): var {
        const p = previews[path];
        if (!p) return null;
        const report = {state: p.state, error: p.error || ""};
        if (p.state === "ready") {
            report.roles = {};
            for (const name of Palette.ROLES) report.roles[name] = hex(p.colors.roles[name]);
            report.glass = p.palette.glass;
        }
        return report;
    }

    Timer { id: previewDelay; interval: 120; onTriggered: root.nextPreview() }
    Process {
        id: listProcess
        command: [root.library, "list", "--json"]
        stdout: StdioCollector { id: listOutput }
        stderr: StdioCollector {}
        onExited: root.accept(listOutput.text)
    }
    Process {
        id: thumbsProcess
        command: [root.library, "thumbnails", "--progress", "--json"]
        stdout: SplitParser { onRead: line => root.thumbnailMade(line) }
        stderr: StdioCollector {}
        onExited: root.generating = false
    }
    Process {
        id: previewProcess
        stdout: StdioCollector { id: previewOutput }
        stderr: StdioCollector {}
        onExited: code => root.previewDone(previewOutput.text, code)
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
        // As if the pointer rested on that wallpaper: its palette preview follows.
        function hover(path: string): bool { return root.hover(path); }
        // As if that wallpaper was clicked: a theme request for it.
        function pick(path: string): bool { return root.pick(path); }
        // What the grid shows for a filter (it also becomes the picker's filter): file names.
        function search(query: string): string {
            root.query = query;
            return JSON.stringify(root.shown.map(item => item.name));
        }
        function inspect(): string {
            return JSON.stringify({visible: root.visible, loading: root.loading, error: root.error,
                count: root.items.length, shown: root.shown.length, query: root.query,
                current: root.current, selected: root.selected, thumbnails: {ready: root.readyCount, generating: root.generating},
                hovered: root.hovered, preview: root.previewReport(root.hovered), previewing: root.previewing,
                applying: root.applying, pending: root.pending, lastPick: root.lastPick,
                lastApplied: root.lastApplied, lastExit: root.lastExit, picks: root.picks, requests: root.requests,
                items: root.items.slice(0, 3)});
        }
    }
}
