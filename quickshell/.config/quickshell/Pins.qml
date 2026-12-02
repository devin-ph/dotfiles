pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland

// Pins (GLOSSARY: Pin): captures floating above every window, each in its own floating window
// titled "Pin <id>" (PinWindow; hypr/rules.lua floats it in the bottom-right corner and shows it on
// every workspace). A pin is small: its capture fitted, shape kept, into 22% of the screen it
// opens on (the focused one).
// Pinning closes the annotator; a double-click on the pin reopens that session (its strokes,
// crop and undo history) and closes the pin. Scrolling on a pin zooms it about the pointer, its
// shape kept: Hyprland resizes and moves the window. Items: {id, path, w, h, session}.
Singleton {
    id: root
    property var items: []
    property int serial: 0
    function screenNamed(name: string): var { return Quickshell.screens.find(s => s.name === name) || Quickshell.screens[0] || null; }
    // `pixels` is the image size.
    function add(path: string, pixels: size, session: var): void {
        const screen = screenNamed(Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "");
        const sw = screen ? screen.width : 1920, sh = screen ? screen.height : 1080;
        const k = Math.min(sw * .22 / pixels.width, sh * .22 / pixels.height);
        items = items.concat([{id: ++serial, path: path, w: Math.round(pixels.width * k), h: Math.round(pixels.height * k), session: session || null}]);
    }
    function remove(id: int): void { items = items.filter(p => p.id !== id); }

    // Zoom: wheel steps gather while the last resize is still being applied.
    property var pending: ({})
    property bool zooming: false
    Component { id: jobComponent; Job {} }
    function zoom(pin: var, factor: real, fx: real, fy: real): void {
        const next = Object.assign({}, pending);
        const prior = next[pin.id];
        next[pin.id] = {pin: pin, factor: (prior ? prior.factor : 1) * factor, fx: fx, fy: fy};
        pending = next;
        if (!zooming) applyZoom();
    }
    function applyZoom(): void {
        const ids = Object.keys(pending);
        if (!ids.length) { zooming = false; return; }
        zooming = true;
        const z = pending[ids[0]];
        const next = Object.assign({}, pending);
        delete next[ids[0]];
        pending = next;
        const title = "Pin " + z.pin.id;
        const job = jobComponent.createObject(root, {command: ["sh", "-c",
            'hyprctl -j clients | jq -r --arg t "$1" \'.[] | select(.title == $t) | "\\(.at[0]) \\(.at[1]) \\(.size[0]) \\(.size[1]) \\(.monitor)"\' | head -1', "sh", title],
            done: (code, out) => {
                const g = out.trim().split(" ").map(Number);
                if (g.length === 5 && g.every(isFinite)) {
                    const monitor = Hyprland.monitors.values.find(m => m.id === g[4]);
                    const screen = screenNamed(monitor ? monitor.name : "");
                    const sw = screen ? screen.width : 1920, sh = screen ? screen.height : 1080;
                    const aspect = z.pin.w / z.pin.h;
                    let w = Math.max(120, Math.min(sw * .95, g[2] * z.factor));
                    let h = w / aspect;
                    if (h > sh * .95) { h = sh * .95; w = h * aspect; }
                    w = Math.round(w); h = Math.round(h);
                    // The point under the pointer stays put.
                    const x = Math.round(g[0] + z.fx * (g[2] - w)), y = Math.round(g[1] + z.fy * (g[3] - h));
                    const target = 'window = "title:^(' + title + ')$"';
                    Hyprland.dispatch("hl.dsp.window.resize({ x = " + w + ", y = " + h + ", relative = false, " + target + " })");
                    Hyprland.dispatch("hl.dsp.window.move({ x = " + x + ", y = " + y + ", relative = false, " + target + " })");
                }
                settle.restart();
            }});
        job.running = true;
    }
    // A frame or two for Hyprland to apply the resize before the next step reads the geometry.
    Timer { id: settle; interval: 30; onTriggered: root.applyZoom() }
    function edit(pin: var): void {
        remove(pin.id);
        const k = pin.session;
        if (k) Annotator.open(k.source, k.origin, k);
        else Annotator.open(pin.path, null, null);
    }
}
