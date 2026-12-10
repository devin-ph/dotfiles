pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

// The notification server. The UI host owns
// org.freedesktop.Notifications: popups (NotificationPopups, layer q0-notifications), actions,
// images, urgency (critical is drawn with the error role), and a history grouped by app, shown
// in the controls popup's notifications view (NotificationCenter). The history is every tracked
// notification: a popup that times out stays in it, only dismissing removes it (transient
// notifications never stay). Do not disturb suppresses popups, except critical ones, and keeps
// the history. Inhibitors (Capture adds one while it captures) hide the popups and pause
// their timeouts until the last one is removed. The history lives in memory: it survives
// config reloads, not a restart of the UI host.
Singleton {
    id: root
    // Popup time when the sender leaves it to the server (expire timeout -1); critical stays.
    readonly property int defaultTimeout: 5000
    readonly property int maxPopups: 4
    // Every tracked notification, oldest first. The bar's badge counts them.
    readonly property var list: server.trackedNotifications.values
    readonly property int count: list.length
    readonly property bool dnd: persisted.dnd
    property var inhibitors: []
    readonly property bool inhibited: inhibitors.length > 0
    property bool hovered: false
    // Where open sheets sit ({sheet, screen, x, width}, x in screen coordinates), so the popups
    // can move aside instead of lying under one (NotificationPopups).
    property var sheetAreas: []
    // Popups, newest first: ListModel rows {nid}; their deadlines (0 = until dismissed) by id.
    readonly property ListModel popups: ListModel {}
    property var deadlines: ({})
    // The power overlay sits above everything: popups wait (paused) until it closes.
    readonly property bool popupsShown: popups.count > 0 && !inhibited && !Power.visible
    // Timeouts stop while the popups are hidden or hovered, and resume where they were.
    readonly property bool paused: inhibited || hovered || Power.visible
    property real pausedAt: 0
    property var hooked: ({})
    property var pendingReplace: ({})
    property var lastActivation: null
    signal toggleRequested()

    // What a click on a notification does instead of focusing its app: `run` in the UI host, or
    // a `command`. A capture's toast opens it in the annotator; a saved capture's opens its folder;
    // a recording's plays it.
    readonly property var handlers: [{
        name: "capture-annotate", app: /^Capture$/, hint: "capture_path",
        run: path => Capture.annotate(path)
    }, {
        name: "capture-folder", app: /^Capture$/, hint: "capture_folder",
        command: path => [Launcher.terminal, "-e", "yazi", path]
    }, {
        name: "recording-play", app: /^Recording$/, hint: "recording_path",
        command: path => ["xdg-open", path]
    }]

    PersistentProperties {
        id: persisted
        reloadableId: "q0-notifications"
        property bool dnd: false
        property var times: ({})
    }
    // Arrival times by id. A hot reload of the config moves `times` to a new JS engine, where
    // the old object reads as undefined ("JSValue can't be reassigned to another engine"):
    // start a fresh table then rather than failing every notification.
    function stamps(): var {
        if (!persisted.times || typeof persisted.times !== "object") persisted.times = {};
        return persisted.times;
    }
    SystemClock { id: clock; precision: SystemClock.Minutes }
    readonly property date now: clock.date

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        bodyMarkupSupported: true
        actionsSupported: true
        imageSupported: true
        persistenceSupported: true
        onNotification: notification => root.receive(notification)
    }
    // Notifications carried over from before a config reload.
    Component.onCompleted: { for (const n of list) hook(n); }

    function find(id: int): var {
        for (const n of list) if (n.id === id) return n;
        return null;
    }
    function urgencyName(n): string {
        return !n ? "" : n.urgency === NotificationUrgency.Critical ? "critical"
            : n.urgency === NotificationUrgency.Low ? "low" : "normal";
    }
    function critical(n): bool { return !!n && n.urgency === NotificationUrgency.Critical; }
    function groupKey(n): string { return n.desktopEntry || n.appName || "notifications"; }
    function appLabel(n): string { return n.appName || n.desktopEntry || "Notification"; }
    // The picture a card shows: the notification's image, else its app icon (a path or a name).
    function imageFor(n): string {
        if (!n) return "";
        if (n.image) return n.image;
        const icon = n.appIcon || "";
        if (icon.startsWith("/")) return "file://" + icon;
        if (icon.startsWith("file://")) return icon;
        return icon ? Quickshell.iconPath(icon, true) : "";
    }
    // A picture of the notification's own (an avatar, cover art, a screenshot: an image file or
    // data), not an icon: a themed icon name in its image (image://icon/...) is the app's icon
    // again, and app_icon always is. Cards show it beside the text, and nothing when there is none.
    // Quickshell wraps an image-path file as image://icon//path: that one is a picture.
    function pictureFor(n): string {
        const image = n && n.image ? String(n.image) : "";
        if (!image.startsWith("image://icon/")) return image;
        const rest = image.slice("image://icon/".length);
        return rest.startsWith("/") ? "file://" + rest : "";
    }
    // The sending app's own icon: its desktop entry's, else the announced icon name, else its
    // name, whichever the icon theme has (an entry's icon is not always installed). libnotify
    // (notify-send -i, udiskie) announces the name as image-path, which reaches us as the image
    // image://icon/NAME.
    function appIconFor(n): string {
        if (!n) return "";
        const entry = DesktopEntries.heuristicLookup(n.desktopEntry || n.appName || "");
        const image = n.image ? String(n.image) : "";
        const named = image.startsWith("image://icon/") && !image.startsWith("image://icon//") ? image.slice("image://icon/".length) : "";
        const names = [entry ? entry.icon : "", n.appIcon && !n.appIcon.includes("/") ? n.appIcon : "", named,
            n.desktopEntry || "", (n.appName || "").toLowerCase()];
        for (const name of names) {
            const path = name ? Quickshell.iconPath(name, true) : "";
            if (path) return path;
        }
        // Some apps announce their icon as a file (kitty).
        const icon = n.appIcon || "";
        return icon.startsWith("/") ? "file://" + icon : icon.startsWith("file://") ? icon : "";
    }
    // Body markup as StyledText without images (a notification never loads a file or URL).
    function bodyText(n): string {
        return n ? String(n.body || "").replace(/<img\b[^>]*>/gi, "").replace(/\n/g, "<br>") : "";
    }
    function since(n, now: date): string {
        const at = n ? root.stamps()[n.id] : undefined;
        if (!at) return "";
        const minutes = Math.floor((now.getTime() - at) / 60000);
        return minutes < 1 ? "now" : minutes < 60 ? minutes + "m" : minutes < 1440 ? Math.floor(minutes / 60) + "h"
            : Qt.formatDate(new Date(at), "d MMM");
    }
    // The history grouped by app: newest group first, newest first within a group.
    readonly property var groups: {
        const map = new Map();
        for (let i = list.length - 1; i >= 0; i--) {
            const n = list[i];
            const key = groupKey(n);
            if (!map.has(key)) map.set(key, {key: key, name: appLabel(n), notifications: []});
            map.get(key).notifications.push(n);
        }
        return Array.from(map.values());
    }

    function timeoutFor(n): int {
        if (n.expireTimeout > 0) return n.expireTimeout;
        if (n.expireTimeout === 0) return 0;
        return critical(n) ? 0 : defaultTimeout;
    }
    function replaced(id: int): void {
        if (pendingReplace[id]) return;
        pendingReplace[id] = true;
        Qt.callLater(() => {
            delete pendingReplace[id];
            const n = find(id);
            if (n) receive(n);
        });
    }
    function hook(n): void {
        if (hooked[n.id]) return;
        const id = n.id;
        n.closed.connect(() => root.forget(id));
        // Quickshell updates a tracked notification in place when replaced by id (`notify-send -r`)
        // without re-emitting server.notification; re-present it once the new fields have landed.
        const onReplaced = () => root.replaced(id);
        n.summaryChanged.connect(onReplaced);
        n.bodyChanged.connect(onReplaced);
        n.urgencyChanged.connect(onReplaced);
        hooked[id] = true;
        if (!root.stamps()[id]) root.stamps()[id] = Date.now();
    }
    function receive(n): void {
        n.tracked = true;
        root.stamps()[n.id] = Date.now();
        hook(n);
        // x-canonical-private-synchronous: a newer notification with the same key replaces it.
        const sync = n.hints["x-canonical-private-synchronous"];
        if (sync) for (const other of list.slice()) if (other !== n && other.hints["x-canonical-private-synchronous"] === sync) other.expire();
        if (dnd && !critical(n)) {
            removePopup(n.id, false);
            if (n.transient) n.expire();
            return;
        }
        addPopup(n);
    }
    function addPopup(n): void {
        removePopup(n.id, false);
        const timeout = timeoutFor(n);
        const deadlines = root.deadlines;
        deadlines[n.id] = timeout > 0 ? (paused ? pausedAt : Date.now()) + timeout : 0;
        root.deadlines = deadlines;
        popups.insert(0, {nid: n.id});
        while (popups.count > maxPopups) removePopup(popups.get(popups.count - 1).nid, true);
    }
    // A popup leaves the screen; `timedOut` drops a transient notification altogether.
    function removePopup(id: int, timedOut: bool): void {
        for (let i = 0; i < popups.count; i++) {
            if (popups.get(i).nid !== id) continue;
            popups.remove(i);
            const deadlines = root.deadlines;
            delete deadlines[id];
            root.deadlines = deadlines;
            const n = find(id);
            if (timedOut && n && n.transient) n.expire();
            return;
        }
    }
    function forget(id: int): void {
        removePopup(id, false);
        delete root.stamps()[id];
        delete hooked[id];
        delete pendingReplace[id];
    }
    onPausedChanged: {
        if (paused) { pausedAt = Date.now(); return; }
        const shift = Date.now() - pausedAt;
        const deadlines = root.deadlines;
        for (const id in deadlines) if (deadlines[id] > 0) deadlines[id] += shift;
        root.deadlines = deadlines;
    }
    Timer {
        interval: 100; repeat: true
        running: root.popups.count > 0 && !root.paused
        onTriggered: {
            const now = Date.now();
            for (let i = root.popups.count - 1; i >= 0; i--) {
                const id = root.popups.get(i).nid;
                const deadline = root.deadlines[id];
                if (deadline > 0 && deadline <= now) root.removePopup(id, true);
            }
        }
    }

    function setDnd(on: bool): void {
        persisted.dnd = on;
        if (on) for (let i = popups.count - 1; i >= 0; i--) {
            const id = popups.get(i).nid;
            if (!critical(find(id))) removePopup(id, true);
        }
    }
    // A sheet reports where it sits while open (PopupSheet); null when it closes.
    function setSheetArea(sheet, area): void {
        const others = sheetAreas.filter(a => a.sheet !== sheet);
        sheetAreas = area ? others.concat([Object.assign({sheet: sheet}, area)]) : others;
    }
    function inhibit(id: string): void { if (!inhibitors.includes(id)) inhibitors = inhibitors.concat([id]); }
    function uninhibit(id: string): void { inhibitors = inhibitors.filter(i => i !== id); }

    // A click on a notification: its handler (a script) or else focus its app, then its default
    // action (which dismisses it unless it is resident), or dismiss it when it has none.
    function activate(n): void {
        if (!n) return;
        // kitty knows which of its windows sent a notification and focuses that one itself when
        // the default action runs; guessed by name, another kitty (the drop-down terminal) wins.
        const own = n.actions.find(a => a.identifier === "default");
        if (own && /^kitty$/.test(n.desktopEntry || n.appName)) {
            lastActivation = {id: n.id, handler: "app", command: null};
            own.invoke();
            return;
        }
        const handler = handlers.find(h => h.app.test(n.appName) && typeof n.hints[h.hint] === "string" && n.hints[h.hint].length > 0);
        const command = handler && handler.run ? null : handler ? handler.command(n.hints[handler.hint])
            : [Quickshell.shellPath("scripts/focus-window.py"), "--app-name", n.appName || "", "--desktop-entry", n.desktopEntry || "",
               "--pid", String(n.hints["sender-pid"] || ""), "--summary", n.summary || ""];
        lastActivation = {id: n.id, handler: handler ? handler.name : "focus-window", command: command};
        if (command) Quickshell.execDetached(command); else handler.run(n.hints[handler.hint]);
        const action = n.actions.find(a => a.identifier === "default");
        if (action) action.invoke(); else n.dismiss();
    }
    function invoke(n, identifier: string): bool {
        if (!n) return false;
        if (identifier === "default") { activate(n); return true; }
        const action = n.actions.find(a => a.identifier === identifier);
        if (!action) return false;
        action.invoke();
        return true;
    }
    function dismiss(n): void { if (n) n.dismiss(); }
    // Dismisses the whole history, or one app's group.
    function clear(key: string): void {
        for (const n of list.slice()) if (!key || groupKey(n) === key) n.dismiss();
    }
    function describe(n): var {
        return {id: n.id, app: n.appName, desktopEntry: n.desktopEntry, summary: n.summary, body: n.body,
            urgency: urgencyName(n), transient: n.transient, resident: n.resident, image: imageFor(n), appIcon: appIconFor(n),
            hints: Object.keys(n.hints).filter(k => ["string", "number", "boolean"].includes(typeof n.hints[k]))
                .reduce((hints, k) => { hints[k] = n.hints[k]; return hints; }, {}),
            actions: n.actions.map(a => ({identifier: a.identifier, text: a.text}))};
    }
    function inspection(): var {
        const shown = [];
        for (let i = 0; i < popups.count; i++) shown.push(popups.get(i).nid);
        return {count: count, dnd: dnd, inhibited: inhibited, inhibitors: inhibitors, sheetAreas: sheetAreas.map(a => ({screen: a.screen, x: a.x, width: a.width})),
            popupsShown: popupsShown, popups: shown, notifications: list.map(n => describe(n)),
            groups: groups.map(g => ({key: g.key, name: g.name, ids: g.notifications.map(n => n.id)})),
            lastActivation: lastActivation};
    }

    // `qs -p ~/.config/quickshell ipc call notifications <function> ...`
    IpcHandler {
        target: "notifications"
        function inspect(): string { return JSON.stringify(root.inspection()); }
        function setDnd(on: bool): void { root.setDnd(on); }
        function toggleDnd(): bool { root.setDnd(!root.dnd); return root.dnd; }
        function inhibit(id: string): void { root.inhibit(id); }
        function uninhibit(id: string): void { root.uninhibit(id); }
        function activate(id: int): bool { const n = root.find(id); root.activate(n); return !!n; }
        function invoke(id: int, action: string): bool { return root.invoke(root.find(id), action); }
        function dismiss(id: int): bool { const n = root.find(id); root.dismiss(n); return !!n; }
        function clear(): void { root.clear(""); }
        // Opens or closes the notifications view on the focused screen's bar.
        function toggle(): void { root.toggleRequested(); }
    }
}
