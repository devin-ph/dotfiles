pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "Fuzzy.js" as Fuzzy

// The launcher's model (theme ADR-0010: one launcher with modes). Each result is a row
// {kind, key, name} plus what drawing and running it needs. Four modes, each a page of
// LauncherView, the search box naming the one in use:
// - apps (Super+R), the default: installed applications (the desktop entries Quickshell finds in
//   the XDG data dirs, minus NoDisplay ones), ranked by a fuzzy match of the query against the
//   name, generic name, keywords and id. An entry's actions (Zen's New Private Window) are ranked
//   with them once a word of the query starts a word of the action's name ("zen private"). Settings
//   is listed as one of the apps, made here from Settings.pages, each page as one of its actions,
//   named as a place in it ("sound" finds "Settings › Sound").
//   Apps and actions launched often rank first among equals; with no query the apps are listed
//   by launch count, then name. When nothing matches, one result searches the web with Zen.
// - files: `/` typed first in apps. Files and folders under home (Files) whose path holds every
//   word of the query, best name match first. Enter opens one in its default app, Shift+Enter
//   shows a file in yazi, in its folder. No query lists nothing.
// - clipboard (Super+V): the history (Clipboard), pinned entries first. Enter copies an entry
//   again; its pin button keeps it; Shift+Delete removes it.
// - emoji (Super+.): with no query, the most picked (Recent), then each Unicode group (`section`).
//   Enter types the emoji into the window that had the keyboard.
// Backspace in an empty search box goes back to apps. LauncherView draws it in LauncherWindow
// (layer q0-launcher). The `launcher` IPC target: toggle, open, close, toggleMode(mode),
// search(query), activate(index, reveal), remove(index), pin(index), launch(id), inspect.
Singleton {
    id: root
    property bool visible: false
    // The card plays its exit while this is set; LauncherWindow unmaps it when that ends.
    property bool closing: false
    readonly property bool shown: visible && !closing
    property string mode: "apps"
    property string query: ""
    property int selected: 0
    // Apps and actions launched from the launcher, by desktop entry id (an action's as
    // "id#action"): {id: count}.
    property var counts: ({})
    readonly property int maxResults: 60
    readonly property int recentEmoji: 12
    readonly property var modes: ["apps", "files", "clipboard", "emoji"]
    readonly property string terminal: Quickshell.env("Q0_TERMINAL") || "kitty"
    readonly property var apps: DesktopEntries.applications.values.filter(entry => !entry.noDisplay).concat([settings])
    // Settings shaped like a desktop entry, its pages as actions.
    readonly property var settings: ({id: "settings", name: "Settings", genericName: "", keywords: ["preferences", "system settings"],
        icon: "preferences-system", runInTerminal: false, command: [], settings: true,
        actions: Settings.pages.map(page => ({id: page.key, name: page.name, label: "Settings › " + page.name, command: []}))})
    // The web row's browser: Zen, which searches with its default engine.
    readonly property var browser: apps.find(entry => entry.id === "zen") || null
    readonly property var results: build(mode, query.trim(), apps, counts, Emoji.items, Emoji.counts, Clipboard.items, Files.items)
    onQueryChanged: selected = 0
    onModeChanged: {
        selected = 0;
        if (mode === "files") Files.load();
        if (mode === "emoji") Emoji.load();
        if (mode === "clipboard") Clipboard.refresh();
    }
    onResultsChanged: selected = Math.max(0, Math.min(selected, results.length - 1))

    function boost(id: string, table: var): real {
        return 14 * Math.log2(1 + (table[id] || 0));
    }
    // An app's id in `counts`, or an action's: "id#action".
    function countId(entry: var, action: var): string { return action ? entry.id + "#" + action.id : entry.id; }
    // A query's words, lowercase.
    function wordsOf(text: string): var { return text.toLowerCase().split(/\s+/).filter(word => word.length); }
    // Whether a word of the query, two letters or more, starts a word of `text` ("pr" in "New
    // Private Window"; a lone "e" would list every action with an E).
    function startsWord(words: var, text: string): bool {
        const parts = String(text || "").toLowerCase().split(/[\s\-_.()\/]+/);
        return words.some(word => word.length > 1 && parts.some(part => part.startsWith(word)));
    }
    // Apps, and the actions a query names, best first: [{entry, action}] (`action` null for an app).
    function rank(text: string, entries: var, table: var): var {
        const q = text.trim();
        const words = wordsOf(q);
        const scored = [];
        for (const entry of entries) {
            const value = q.length ? Fuzzy.best(q, [[entry.name, 1], [entry.genericName, .72],
                [Array.from(entry.keywords || []).join(" "), .62], [entry.id, .55]]) : 0;
            if (value >= 0) scored.push({entry: entry, action: null, score: value + boost(entry.id, table)});
            if (!q.length) continue;
            // Each word against "App Action", so the words can come in any order ("private zen").
            for (const action of Array.from(entry.actions || [])) {
                if (!startsWord(words, action.name)) continue;
                const label = entry.name + " " + action.name;
                const fits = words.map(word => Fuzzy.best(word, [[label, 1], [action.name, 1]]));
                if (fits.every(fit => fit >= 0))
                    scored.push({entry: entry, action: action, score: fits.reduce((sum, fit) => sum + fit, 0) / fits.length + boost(countId(entry, action), table)});
            }
        }
        scored.sort((a, b) => b.score - a.score || a.entry.name.localeCompare(b.entry.name));
        return scored.slice(0, maxResults);
    }
    // Files and folders whose path holds every word, best first: each word scored against the
    // name, then the path, a little less for each folder deeper.
    function rankFiles(q: string, files: var): var {
        if (!q.length) return [];
        const words = wordsOf(Files.fold(q));
        const scored = [];
        for (const item of files) {
            if (!words.every(word => item.searchText.includes(word))) continue;
            let value = 0;
            for (const word of words) value += Fuzzy.best(word, [[item.foldName, 1], [item.foldPath, .6]]);
            scored.push({item: item, score: value / words.length - 6 * item.depth});
        }
        scored.sort((a, b) => b.score - a.score || a.item.rel.length - b.item.rel.length || a.item.rel.localeCompare(b.item.rel));
        return scored.slice(0, maxResults).map(({item}) => ({kind: "file", key: "file:" + item.rel, item: item, name: item.name}));
    }
    // The matches worth listing, best first, in the source's order among equals (the engine's
    // sort is not stable): once something matches well, letters merely scattered through a long
    // name do not.
    function strongest(scored: var): var {
        const matched = scored.map((item, index) => Object.assign({index: index}, item)).filter(item => item.score >= 0);
        const best = matched.reduce((top, item) => Math.max(top, item.score), 0);
        return matched.filter(item => item.score >= best * .5)
            .sort((a, b) => b.score + (b.boost || 0) - a.score - (a.boost || 0) || a.index - b.index);
    }
    function build(mode: string, q: string, entries: var, table: var, emoji: var, emojiCounts: var, clips: var, files: var): var {
        if (mode === "files") return rankFiles(q, files);
        if (mode === "emoji") {
            const row = (item, section, prefix) => ({kind: "emoji", key: prefix + item.glyph, section: section,
                name: item.name, glyph: item.glyph});
            // No query: the most picked first (Recent), then every emoji under its Unicode group.
            if (!q.length) {
                const recent = emoji.filter(item => emojiCounts[item.glyph])
                    .sort((a, b) => emojiCounts[b.glyph] - emojiCounts[a.glyph]).slice(0, recentEmoji);
                return recent.map(item => row(item, "Recent", "recent:")).concat(emoji.map(item => row(item, item.group, "emoji:")));
            }
            const scored = [];
            for (const item of emoji) {
                const value = q.length ? Fuzzy.best(q, [[item.name, 1], [item.group, .5]]) : 0;
                if (value >= 0) scored.push({item: item, score: value, boost: boost(item.glyph, emojiCounts)});
            }
            return strongest(scored).map(({item}) => row(item, "", "emoji:"));
        }
        if (mode === "clipboard") {
            // Every word of the query, anywhere in the entry; pinned first, then newest first.
            const words = wordsOf(q);
            return clips.filter(item => {
                const text = item.image ? "image " + item.format : item.text.toLowerCase();
                return words.every(word => text.includes(word));
            }).map(item => ({kind: "clip", key: "clip:" + item.id, item: item,
                name: item.image ? item.width + " × " + item.height + " · " + String(item.format).toUpperCase() + " · " + item.size : item.text}));
        }
        const found = rank(q, entries, table);
        const rows = found.map(({entry, action}) => action
            ? {kind: "action", key: "action:" + countId(entry, action), entry: entry, action: action, name: action.label || action.name,
               icon: entry.icon || "application-x-executable"}
            : {kind: "app", key: "app:" + entry.id, entry: entry, name: entry.name, icon: entry.icon || "application-x-executable"});
        if (q.length && !found.length && browser)
            rows.push({kind: "web", key: "web", query: q, name: "Search the web", symbol: "local/globe"});
        return rows;
    }

    function find(id: string): var { return apps.find(entry => entry.id === id) || null; }
    // The command a desktop entry or one of its actions runs: its Exec (field codes removed by
    // Quickshell), in a terminal when the entry says Terminal=true.
    function command(entry: var, action: var): var {
        const argv = Array.from((action || entry).command || []);
        return entry.runInTerminal ? [terminal, "-e"].concat(argv) : argv;
    }
    function launch(entry: var, action: var): bool {
        if (!entry) return false;
        if (entry.settings) Settings.open(action ? action.id : "");
        else {
            const argv = command(entry, action);
            if (!argv.length) return false;
            const context = {command: argv};
            if (entry.workingDirectory) context.workingDirectory = entry.workingDirectory;
            Quickshell.execDetached(context);
        }
        const id = countId(entry, action);
        const next = Object.assign({}, counts);
        next[id] = (next[id] || 0) + 1;
        counts = next;
        history.setText(JSON.stringify(next) + "\n");
        close();
        return true;
    }
    // A file or folder in its default app (a folder opens in yazi), or in yazi: a file under the
    // cursor in its folder, a folder opened. gio, not xdg-open: away from a known desktop,
    // xdg-open runs a Terminal=true app (Neovim) with no terminal; gio uses xdg-terminal-exec.
    function openFile(item: var, reveal: bool): void {
        Quickshell.execDetached(reveal ? [terminal, "-e", "yazi", item.path] : ["gio", "open", item.path]);
    }
    // An emoji goes to the window that had the keyboard: typed by wtype once the launcher has
    // let go of the keyboard (it unmaps after its exit), or copied when wtype is missing. Reopened
    // before then, the launcher would get it, so it is copied instead.
    property string typing: ""
    function type(glyph: string): void {
        typing = glyph;
        close();
        typeLater.restart();
    }
    function deliver(copy: bool): void {
        typeLater.stop();
        if (!typing.length) return;
        const script = copy ? 'printf %s "$1" | wl-copy'
            : 'if command -v wtype >/dev/null; then exec wtype -- "$1"; else printf %s "$1" | wl-copy; fi';
        Quickshell.execDetached(["sh", "-c", script, "sh", typing]);
        typing = "";
    }
    Timer {
        id: typeLater
        interval: Theme.motionClose + 120
        onTriggered: root.deliver(false)
    }
    // `reveal` (Shift+Enter) shows a file in yazi instead of opening it.
    function activate(row: var, reveal: bool): bool {
        if (!row) return false;
        if (row.kind === "app" || row.kind === "action") return launch(row.entry, row.action || null);
        if (row.kind === "emoji") {
            Emoji.picked(row.glyph);
            type(row.glyph);
            return true;
        }
        if (row.kind === "clip") Clipboard.copy(row.item);
        else if (row.kind === "file") openFile(row.item, !!reveal);
        else if (row.kind === "web") Quickshell.execDetached(command(browser, null).concat(["--search", row.query]));
        else return false;
        close();
        return true;
    }
    function activateSelected(reveal: bool): bool { return activate(results[selected] || null, reveal); }
    function remove(row: var): bool {
        if (!row || row.kind !== "clip") return false;
        Clipboard.remove(row.item);
        return true;
    }
    function removeSelected(): void { remove(results[selected] || null); }
    function pin(row: var): bool {
        if (!row || row.kind !== "clip") return false;
        Clipboard.togglePin(row.item);
        return true;
    }
    function move(step: int): void {
        if (results.length) selected = Math.max(0, Math.min(results.length - 1, selected + step));
    }
    // `/` typed first in apps is not searched for: it switches to files, keeping what follows it.
    function setQuery(text: string): void {
        if (mode === "apps" && text.startsWith("/")) { mode = "files"; query = text.slice(1); }
        else query = text;
    }
    // The mode first: the page pushed out keeps the rows it had (LauncherView.takeResults).
    function setMode(next: string): void { if (modes.includes(next)) { mode = next; query = ""; } }
    function open(): void { openMode("apps"); }
    function openMode(next: string): void {
        if (!modes.includes(next)) return;
        deliver(true);
        query = "";
        if (mode === next) modeChanged(); else mode = next;
        selected = 0;
        closing = false;
        visible = true;
    }
    function close(): void { if (visible) closing = true; }
    // LauncherWindow, once the exit has played.
    // Unmapped first, so the end of `closing` reads as an exit that finished, not a reopening.
    function closed(): void { if (closing) { visible = false; closing = false; } }
    function toggle(): void { toggleMode("apps"); }
    // The mode's key again closes the launcher; another mode's key switches to it.
    function toggleMode(next: string): void {
        if (shown && mode === next) close();
        else if (shown) setMode(next);
        else openMode(next);
    }
    function describe(row: var): var {
        const out = {kind: row.kind, name: row.name};
        if (row.kind === "app" || row.kind === "action")
            Object.assign(out, {id: row.entry.id, action: row.action ? row.action.id : undefined, icon: row.icon, terminal: row.entry.runInTerminal,
                command: command(row.entry, row.action || null)});
        if (row.kind === "file") Object.assign(out, {path: row.item.path, folder: row.item.folder, directory: row.item.directory, icon: Files.icon(row.item)});
        if (row.kind === "emoji" && row.section) out.section = row.section;
        if (row.kind === "emoji") out.glyph = row.glyph;
        if (row.kind === "clip") Object.assign(out, {id: row.item.id, pinned: !!row.item.pinned});
        return out;
    }

    FileView {
        id: history
        path: Quickshell.statePath("launcher-history.json")
        blockLoading: true
        printErrors: false
        atomicWrites: true
        onLoaded: {
            try {
                const data = JSON.parse(text());
                if (data && typeof data === "object" && !Array.isArray(data)) root.counts = data;
            } catch (e) {}
        }
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void { root.toggle(); }
        function open(): void { root.open(); }
        function close(): void { root.close(); }
        // apps, files, clipboard or emoji; the keys send the three that have one (ui-host-toggle launcher MODE).
        function toggleMode(mode: string): void { root.toggleMode(mode); }
        // What the launcher lists for a query in its current mode. It also becomes the query.
        function search(query: string): string {
            root.setQuery(query);
            return JSON.stringify(root.results.slice(0, 10).map(row => root.describe(row)));
        }
        // `reveal`: Shift+Enter (a file shown in yazi).
        function activate(index: int, reveal: bool): bool {
            if (index >= 0 && index < root.results.length) root.selected = index;
            return root.activate(root.results[index] || null, reveal);
        }
        // Removes a clipboard history row (Shift+Delete).
        function remove(index: int): bool { return root.remove(root.results[index] || null); }
        // Pins a clipboard row, or unpins a pinned one (its pin button).
        function pin(index: int): bool { return root.pin(root.results[index] || null); }
        function launch(id: string): bool { return root.launch(root.find(id)); }
        function inspect(): string {
            return JSON.stringify({visible: root.visible, closing: root.closing, mode: root.mode, query: root.query, selected: root.selected,
                apps: root.apps.length, files: Files.items.length, emoji: Emoji.items.length, clipboard: Clipboard.items.length, pins: Clipboard.pins.length,
                results: root.results.slice(0, 10).map(row => root.describe(row))});
        }
    }
}
