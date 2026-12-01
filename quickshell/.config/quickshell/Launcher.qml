pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "Fuzzy.js" as Fuzzy

// The launcher's model (theme ADR-0010: one launcher with modes). Each result is a row
// {kind, key, name, detail} plus what drawing and running it needs. The modes:
// - apps, the default: installed applications (the desktop entries Quickshell finds in the XDG
//   data dirs, minus NoDisplay ones), ranked by a fuzzy match of the query against the name,
//   generic name, keywords and id. Apps launched often rank first among equals; with no query
//   they are listed by launch count, then name. A maths query is answered in the first row
//   (Calculator); when no app matches, the last row searches the web with Zen.
// - commands, typed ">" first: lock, sleep, log out, reboot and power off (those three open the
//   power overlay at their switch, which still has to be held), the performance profiles, do not
//   disturb, night light, the charge limit, starting or stopping a recording, a random wallpaper, clearing
//   the clipboard history.
// - emoji, typed ":" first or opened with Super+. (Emoji): Enter copies one.
// - clipboard, opened with Super+V (Clipboard): Enter copies an entry again, Shift+Delete
//   removes it.
// Backspace in an empty search box goes back to apps. LauncherView draws it in LauncherWindow
// (layer q0-launcher). The `launcher` IPC target: toggle, open, close, toggleMode(mode),
// search(query), activate(index), remove(index), launch(id), inspect.
Singleton {
    id: root
    property bool visible: false
    property string mode: "apps"
    property string query: ""
    property int selected: 0
    // Apps launched from the launcher, by desktop entry id: {id: count}.
    property var counts: ({})
    readonly property int maxResults: 50
    readonly property var modes: ["apps", "commands", "emoji", "clipboard"]
    // The first character that switches apps to another mode.
    readonly property var prefixes: ({">": "commands", ":": "emoji"})
    readonly property string terminal: Quickshell.env("Q0_TERMINAL") || "kitty"
    readonly property var apps: DesktopEntries.applications.values.filter(entry => !entry.noDisplay)
    // The web row's browser: Zen, which searches with its default engine.
    readonly property var browser: apps.find(entry => entry.id === "zen") || null
    readonly property var commands: commandList(Performance.available, Performance.selected, Notifications.dnd,
        Battery.limitAvailable, Battery.limitOn, Recorder.recording, NightLight.available, NightLight.on)
    readonly property var results: build(mode, query.trim(), apps, counts, Calculator.asked, Calculator.answer,
        commands, Emoji.items, Emoji.counts, Clipboard.items)
    onQueryChanged: { selected = 0; if (mode === "apps") Calculator.ask(query); }
    onModeChanged: {
        selected = 0;
        if (mode === "emoji") Emoji.load();
        if (mode === "clipboard") Clipboard.refresh();
    }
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
    // The matches worth listing, best first, in the source's order among equals (the engine's
    // sort is not stable): once something matches well, letters merely scattered through a long
    // name do not.
    function strongest(scored: var): var {
        const matched = scored.map((item, index) => Object.assign({index: index}, item)).filter(item => item.score >= 0);
        const best = matched.reduce((top, item) => Math.max(top, item.score), 0);
        return matched.filter(item => item.score >= best * .5)
            .sort((a, b) => b.score + (b.boost || 0) - a.score - (a.boost || 0) || a.index - b.index);
    }
    function build(mode: string, q: string, entries: var, table: var, asked: string, answer: string,
                   commandRows: var, emoji: var, emojiCounts: var, clips: var): var {
        if (mode === "commands") {
            if (!q.length) return commandRows;
            return strongest(commandRows.map(row => ({row: row, score: Fuzzy.best(q, [[row.name, 1], [row.keywords, .7], [row.detail, .5]])})))
                .map(item => item.row);
        }
        if (mode === "emoji") {
            const scored = [];
            for (const item of emoji) {
                const value = q.length ? Fuzzy.best(q, [[item.name, 1], [item.group, .5]]) : 0;
                if (value >= 0) scored.push({item: item, score: value, boost: boost(item.glyph, emojiCounts)});
            }
            return strongest(scored).slice(0, maxResults).map(({item}) => ({kind: "emoji", key: "emoji:" + item.glyph,
                name: item.name, detail: item.group, glyph: item.glyph}));
        }
        if (mode === "clipboard") {
            // Every word of the query, anywhere in the entry; newest first.
            const words = q.toLowerCase().split(/\s+/).filter(word => word.length);
            return clips.filter(item => {
                const text = item.image ? "image " + item.format : item.text.toLowerCase();
                return words.every(word => text.includes(word));
            }).map(item => ({kind: "clip", key: "clip:" + item.id, item: item,
                name: item.image ? "Image" : item.text,
                detail: item.image ? String(item.format).toUpperCase() + " · " + item.width + " × " + item.height + " · " + item.size : ""}));
        }
        const rows = [];
        if (q.length && asked === q && answer.length)
            rows.push({kind: "calc", key: "calc", name: answer, detail: "Copy the answer", symbol: "local/calculator"});
        const found = rank(q, entries, table);
        for (const entry of found) rows.push({kind: "app", key: "app:" + entry.id, entry: entry, name: entry.name,
            detail: entry.genericName || entry.comment || "", icon: entry.icon || "application-x-executable"});
        if (q.length && !found.length && browser)
            rows.push({kind: "web", key: "web", query: q, name: "Search the web: " + q, detail: browser.name, symbol: "local/globe"});
        return rows;
    }
    function commandList(profilesShown: bool, profile: string, dnd: bool, limitShown: bool, limitOn: bool, recording: bool, nightShown: bool, night: bool): var {
        const overlay = "Hold to confirm in the power overlay";
        const list = [
            {id: "lock", name: "Lock", symbol: "status/system-lock-screen", keywords: "screen"},
            {id: "sleep", name: "Sleep", symbol: "local/sleep", keywords: "suspend"},
            {id: "logout", name: "Log out", detail: overlay, symbol: "system-log-out", keywords: "exit session sign out"},
            {id: "reboot", name: "Reboot", detail: overlay, symbol: "system-reboot", keywords: "restart"},
            {id: "poweroff", name: "Power off", detail: overlay, symbol: "system-shutdown", keywords: "shutdown shut down"}];
        if (profilesShown) for (const p of Performance.profiles) {
            if (!Performance.supported(p.key)) continue;
            list.push({id: "profile:" + p.key, name: p.label, detail: "Performance profile" + (p.key === profile ? " · current" : ""),
                symbol: p.symbol, keywords: "performance profile power"});
        }
        list.push({id: "dnd", name: dnd ? "Turn off do not disturb" : "Turn on do not disturb",
            symbol: dnd ? "legacy/preferences-system-notifications" : "status/notifications-disabled", keywords: "dnd notifications quiet"});
        if (nightShown) list.push({id: "night-light", name: night ? "Turn off night light" : "Turn on night light",
            symbol: "local/moon", keywords: "night light warm blue screen hyprsunset"});
        if (limitShown) list.push({id: "charge-limit", name: limitOn ? "Turn off the charge limit" : "Turn on the charge limit",
            detail: limitOn ? "Charge to 100%" : "Stop charging at " + Battery.chargeLimit + "%",
            symbol: limitOn ? "local/battery-full" : "local/battery-high", keywords: "battery charge limit full 80 100"});
        list.push({id: "record", name: recording ? "Stop recording" : "Record the screen",
            symbol: recording ? "local/stop" : "local/video-camera", keywords: "recording video screencast capture"});
        list.push({id: "wallpaper", name: "Random wallpaper", symbol: "local/shuffle", keywords: "background theme"});
        list.push({id: "clear-clipboard", name: "Clear the clipboard history", symbol: "local/trash", keywords: "wipe"});
        return list.map(command => Object.assign({kind: "command", key: "command:" + command.id}, command));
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
    function copy(text: string): void { Quickshell.execDetached(["wl-copy", "--", text]); }
    function notify(args: var): void { Quickshell.execDetached(["notify-send", "-t", "4000", "--transient"].concat(args)); }
    // Run `then` once the launcher's layer has left the screen: Hyprland fades it out for 150 ms
    // (hypr/animations.lua), and hyprlock, which locks before sleep, captures the screen.
    function afterClose(then: var): void { close(); fade.then = then; fade.restart(); }
    Timer { id: fade; property var then: null; interval: 250; onTriggered: if (then) then() }
    function activate(row: var): bool {
        if (!row) return false;
        if (row.kind === "app") return launch(row.entry);
        if (row.kind === "command") return run(row.id);
        // qalc writes a minus as U+2212; pasted elsewhere it must stay a number.
        if (row.kind === "calc") copy(row.name.replace(/\u2212/g, "-"));
        else if (row.kind === "emoji") { Emoji.picked(row.glyph); copy(row.glyph); }
        else if (row.kind === "clip") Clipboard.copy(row.item);
        else if (row.kind === "web") Quickshell.execDetached(command(browser).concat(["--search", row.query]));
        else return false;
        close();
        return true;
    }
    function run(id: string): bool {
        if (id === "lock") { close(); Power.lock(); }
        else if (id === "sleep") afterClose(() => Power.run("sleep"));
        else if (["logout", "reboot", "poweroff"].includes(id)) { close(); Power.openAt(null, id); }
        else if (id.startsWith("profile:")) { Performance.setProfile(id.slice(8)); close(); }
        else if (id === "dnd") { Notifications.setDnd(!Notifications.dnd); close(); }
        else if (id === "night-light") { NightLight.toggle(); close(); }
        else if (id === "charge-limit") { Battery.setChargeLimit(!Battery.limitOn); close(); }
        // The overlay waits for the launcher to fade, as the Capture entry does.
        else if (id === "record") { close(); Capture.toggleRecording(300); }
        else if (id === "wallpaper") { close(); Quickshell.execDetached([Quickshell.env("HOME") + "/.local/bin/wallpaper-random"]); }
        else if (id === "clear-clipboard") {
            close();
            Clipboard.wipe(ok => notify(["-a", "Clipboard", "-i", "edit-paste", ok ? "Clipboard history cleared" : "Could not clear the clipboard history"]));
        }
        else return false;
        return true;
    }
    function activateSelected(): bool { return activate(results[selected] || null); }
    function remove(row: var): bool {
        if (!row || row.kind !== "clip") return false;
        Clipboard.remove(row.item);
        return true;
    }
    function removeSelected(): void { remove(results[selected] || null); }
    function move(step: int): void {
        if (results.length) selected = Math.max(0, Math.min(results.length - 1, selected + step));
    }
    // What the search box holds: in apps, a leading ">" or ":" switches mode and is dropped.
    function setQuery(text: string): void {
        if (mode === "apps" && prefixes[text.charAt(0)]) { mode = prefixes[text.charAt(0)]; text = text.slice(1); }
        query = text;
    }
    function setMode(next: string): void { if (modes.includes(next)) { query = ""; mode = next; } }
    function open(): void { openMode("apps"); }
    function openMode(next: string): void {
        if (!modes.includes(next)) return;
        query = "";
        if (mode === next) modeChanged(); else mode = next;
        selected = 0;
        visible = true;
    }
    function close(): void { visible = false; }
    function toggle(): void { toggleMode("apps"); }
    // The mode's key again closes the launcher; another mode's key switches to it.
    function toggleMode(next: string): void {
        if (visible && mode === next) close();
        else if (visible) setMode(next);
        else openMode(next);
    }
    function describe(row: var): var {
        const out = {kind: row.kind, name: row.name, detail: row.detail};
        if (row.kind === "app") Object.assign(out, {id: row.entry.id, icon: row.icon, terminal: row.entry.runInTerminal, command: command(row.entry)});
        if (row.kind === "command") out.id = row.id;
        if (row.kind === "emoji") out.glyph = row.glyph;
        if (row.kind === "clip") out.id = row.item.id;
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
        // apps, commands, emoji or clipboard (ui-host-toggle launcher MODE).
        function toggleMode(mode: string): void { root.toggleMode(mode); }
        // What the launcher lists for a query in its current mode (in apps, a prefix switches
        // mode). It also becomes the launcher's query.
        function search(query: string): string {
            root.setQuery(query);
            return JSON.stringify(root.results.slice(0, 10).map(row => root.describe(row)));
        }
        function activate(index: int): bool { return root.activate(root.results[index] || null); }
        // Removes a clipboard history row (Shift+Delete).
        function remove(index: int): bool { return root.remove(root.results[index] || null); }
        function launch(id: string): bool { return root.launch(root.find(id)); }
        function inspect(): string {
            return JSON.stringify({visible: root.visible, mode: root.mode, query: root.query, selected: root.selected,
                apps: root.apps.length, emoji: Emoji.items.length, clipboard: Clipboard.items.length,
                calculator: {asked: Calculator.asked, answer: Calculator.answer},
                results: root.results.slice(0, 10).map(row => root.describe(row))});
        }
    }
}
