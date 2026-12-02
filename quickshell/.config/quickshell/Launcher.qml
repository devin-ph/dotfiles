pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "Fuzzy.js" as Fuzzy

// The launcher's model (theme ADR-0010: one launcher with modes). Each result is a row
// {kind, key, name, detail} plus what drawing and running it needs. Three modes, each a page of
// LauncherView, the search box naming the one in use:
// - apps (Super+R), the default: installed applications (the desktop entries Quickshell finds in
//   the XDG data dirs, minus NoDisplay ones), ranked by a fuzzy match of the query against the
//   name, generic name, keywords and id. Apps launched often rank first among equals; with no
//   query they are listed by launch count, then name. When no app matches, one result searches
//   the web with Zen.
// - clipboard (Super+V): the history (Clipboard), pinned entries first. Enter copies an entry
//   again; its pin button keeps it; Shift+Delete removes it.
// - emoji (Super+.): with no query, the most picked (Recent), then each Unicode group (`section`).
//   Enter types the emoji into the window that had the keyboard. One that comes
//   in skin tones offers them first (`skinRow`): Left/Right choose, Enter types it, Escape goes back.
// Backspace in an empty search box goes back to apps. LauncherView draws it in LauncherWindow
// (layer q0-launcher). The `launcher` IPC target: toggle, open, close, toggleMode(mode),
// search(query), activate(index), remove(index), pin(index), launch(id), inspect.
Singleton {
    id: root
    property bool visible: false
    // The card plays its exit while this is set; LauncherWindow unmaps it when that ends.
    property bool closing: false
    readonly property bool shown: visible && !closing
    property string mode: "apps"
    property string query: ""
    property int selected: 0
    // The emoji row whose skin tones are offered, and the one chosen (0 is the emoji itself).
    property var skinRow: null
    property int skinTone: 0
    // Apps launched from the launcher, by desktop entry id: {id: count}.
    property var counts: ({})
    readonly property int maxResults: 60
    readonly property int recentEmoji: 12
    readonly property var modes: ["apps", "clipboard", "emoji"]
    readonly property string terminal: Quickshell.env("Q0_TERMINAL") || "kitty"
    readonly property var apps: DesktopEntries.applications.values.filter(entry => !entry.noDisplay)
    // The web row's browser: Zen, which searches with its default engine.
    readonly property var browser: apps.find(entry => entry.id === "zen") || null
    readonly property var results: build(mode, query.trim(), apps, counts, Emoji.items, Emoji.counts, Clipboard.items)
    onQueryChanged: { selected = 0; skinRow = null; }
    onModeChanged: {
        selected = 0;
        skinRow = null;
        if (mode === "emoji") Emoji.load();
        if (mode === "clipboard") Clipboard.refresh();
    }
    onResultsChanged: selected = Math.max(0, Math.min(selected, results.length - 1))
    onSelectedChanged: skinRow = null

    function boost(id: string, table: var): real {
        return 14 * Math.log2(1 + (table[id] || 0));
    }
    function rank(text: string, entries: var, table: var): var {
        const q = text.trim();
        const scored = [];
        for (const entry of entries) {
            let value = 0;
            if (q.length) {
                value = Fuzzy.best(q, [[entry.name, 1], [entry.genericName, .72],
                    [Array.from(entry.keywords || []).join(" "), .62], [entry.id, .55]]);
                if (value < 0) continue;
            }
            scored.push({entry: entry, score: value + boost(entry.id, table)});
        }
        scored.sort((a, b) => b.score - a.score || a.entry.name.localeCompare(b.entry.name));
        return scored.slice(0, maxResults).map(item => item.entry);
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
    function build(mode: string, q: string, entries: var, table: var, emoji: var, emojiCounts: var, clips: var): var {
        if (mode === "emoji") {
            const row = (item, section, prefix) => ({kind: "emoji", key: prefix + item.glyph, section: section,
                name: item.name, glyph: item.glyph, skinTones: item.skinTones});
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
            const words = q.toLowerCase().split(/\s+/).filter(word => word.length);
            return clips.filter(item => {
                const text = item.image ? "image " + item.format : item.text.toLowerCase();
                return words.every(word => text.includes(word));
            }).map(item => ({kind: "clip", key: "clip:" + item.id, item: item,
                name: item.image ? item.width + " × " + item.height + " · " + String(item.format).toUpperCase() + " · " + item.size : item.text}));
        }
        const found = rank(q, entries, table);
        const rows = found.map(entry => ({kind: "app", key: "app:" + entry.id, entry: entry, name: entry.name,
            icon: entry.icon || "application-x-executable"}));
        if (q.length && !found.length && browser)
            rows.push({kind: "web", key: "web", query: q, name: "Search the web", symbol: "local/globe"});
        return rows;
    }

    function find(id: string): var { return apps.find(entry => entry.id === id) || null; }
    // The command a desktop entry runs: its Exec (field codes removed by Quickshell), in a
    // terminal when Terminal=true.
    function command(entry: var): var {
        const argv = Array.from(entry.command || []);
        return entry.runInTerminal ? [terminal, "-e"].concat(argv) : argv;
    }
    function launch(entry: var): bool {
        if (!entry) return false;
        const argv = command(entry);
        if (!argv.length) return false;
        const context = {command: argv};
        if (entry.workingDirectory) context.workingDirectory = entry.workingDirectory;
        Quickshell.execDetached(context);
        const next = Object.assign({}, counts);
        next[entry.id] = (next[entry.id] || 0) + 1;
        counts = next;
        history.setText(JSON.stringify(next) + "\n");
        close();
        return true;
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
    function activate(row: var): bool {
        if (!row) return false;
        if (row.kind === "app") return launch(row.entry);
        if (row.kind === "emoji") {
            if (row.skinTones && row.skinTones.length && skinRow !== row) { skinRow = row; skinTone = 0; return true; }
            const glyph = skinRow === row && skinTone > 0 ? row.skinTones[skinTone - 1] : row.glyph;
            Emoji.picked(row.glyph);
            type(glyph);
            return true;
        }
        if (row.kind === "clip") Clipboard.copy(row.item);
        else if (row.kind === "web") Quickshell.execDetached(command(browser).concat(["--search", row.query]));
        else return false;
        close();
        return true;
    }
    function activateSelected(): bool { return activate(results[selected] || null); }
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
        if (skinRow) { skinTone = Math.max(0, Math.min(skinRow.skinTones.length, skinTone + step)); return; }
        if (results.length) selected = Math.max(0, Math.min(results.length - 1, selected + step));
    }
    function setQuery(text: string): void { query = text; }
    function setMode(next: string): void { if (modes.includes(next)) { query = ""; mode = next; } }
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
        if (row.kind === "app") Object.assign(out, {id: row.entry.id, icon: row.icon, terminal: row.entry.runInTerminal, command: command(row.entry)});
        if (row.kind === "emoji" && row.section) out.section = row.section;
        if (row.kind === "emoji") Object.assign(out, {glyph: row.glyph, skinTones: row.skinTones || []});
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
        // apps, clipboard or emoji (ui-host-toggle launcher MODE).
        function toggleMode(mode: string): void { root.toggleMode(mode); }
        // What the launcher lists for a query in its current mode. It also becomes the query.
        function search(query: string): string {
            root.setQuery(query);
            return JSON.stringify(root.results.slice(0, 10).map(row => root.describe(row)));
        }
        function activate(index: int): bool {
            if (index >= 0 && index < root.results.length) root.selected = index;
            return root.activate(root.results[index] || null);
        }
        // Removes a clipboard history row (Shift+Delete).
        function remove(index: int): bool { return root.remove(root.results[index] || null); }
        // Pins a clipboard row, or unpins a pinned one (its pin button).
        function pin(index: int): bool { return root.pin(root.results[index] || null); }
        function launch(id: string): bool { return root.launch(root.find(id)); }
        function inspect(): string {
            return JSON.stringify({visible: root.visible, closing: root.closing, mode: root.mode, query: root.query, selected: root.selected,
                skinRow: root.skinRow ? root.skinRow.glyph : null, skinTone: root.skinTone,
                apps: root.apps.length, emoji: Emoji.items.length, clipboard: Clipboard.items.length, pins: Clipboard.pins.length,
                results: root.results.slice(0, 10).map(row => root.describe(row))});
        }
    }
}
