pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "Fuzzy.js" as Fuzzy

// The app launcher's model (spec: UI host; ADR-0005; ticket 14): installed applications (the
// desktop entries Quickshell finds in the XDG data dirs, minus NoDisplay ones), ranked by a
// fuzzy match of the query against the name, generic name, keywords and id. Apps launched
// often rank first among equals; with no query they are listed by launch count, then name.
// LauncherView draws it in LauncherWindow (layer q0-launcher). The `launcher` IPC target:
// toggle, open, close, search(query), launch(id), inspect.
Singleton {
    id: root
    property bool visible: false
    property string query: ""
    property int selected: 0
    // Apps launched from the launcher, by desktop entry id: {id: count}.
    property var counts: ({})
    readonly property int maxResults: 50
    readonly property string terminal: Quickshell.env("Q0_TERMINAL") || "kitty"
    readonly property var apps: DesktopEntries.applications.values.filter(entry => !entry.noDisplay)
    readonly property var results: rank(query, apps, counts)
    onQueryChanged: selected = 0
    onResultsChanged: selected = Math.max(0, Math.min(selected, results.length - 1))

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
    function launchSelected(): bool { return launch(results[selected] || null); }
    function move(step: int): void {
        if (results.length) selected = Math.max(0, Math.min(results.length - 1, selected + step));
    }
    function open(): void { query = ""; selected = 0; visible = true; }
    function close(): void { visible = false; }
    function toggle(): void { if (visible) close(); else open(); }
    function describe(entry: var): var {
        return {id: entry.id, name: entry.name, genericName: entry.genericName, icon: entry.icon,
            terminal: entry.runInTerminal, command: command(entry)};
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
        // What the launcher lists for a query (it also becomes the launcher's query).
        function search(query: string): string {
            root.query = query;
            return JSON.stringify(root.results.slice(0, 10).map(entry => root.describe(entry)));
        }
        function launch(id: string): bool { return root.launch(root.find(id)); }
        function inspect(): string {
            return JSON.stringify({visible: root.visible, query: root.query, selected: root.selected,
                apps: root.apps.length, results: root.results.slice(0, 10).map(entry => root.describe(entry))});
        }
    }
}
