pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Settings (GLOSSARY: Settings, Page): the window that holds everything about an area of the
// system, one page per area, written straight into the system's own stores (repo docs/adr/0009).
// SettingsWindow draws it. The launcher lists it among the apps and each page as one of its
// actions, read from `pages` (so a new page is found there with nothing else to change), and the
// control centre's panels open their page.
// The `settings` IPC target: present (the page last shown), open(page), close, inspect.
Singleton {
    id: root
    property bool visible: false
    // The pages that exist, in the column's order.
    readonly property var pages: [
        {key: "sound", name: "Sound", symbol: "local/speaker-hifi"},
        {key: "network", name: "Network", symbol: "local/wifi-high"},
        {key: "bluetooth", name: "Bluetooth", symbol: "local/bluetooth"},
        {key: "power", name: "Power", symbol: "local/battery-charging", shown: Battery.available || Performance.available},
        {key: "input", name: "Input", symbol: "local/keyboard"},
        {key: "about", name: "About", symbol: Battery.available ? "local/laptop" : "local/desktop"}
    ].filter(p => p.shown !== false)
    property string page: pages[0].key
    onPagesChanged: if (!pages.some(p => p.key === page)) page = pages[0].key
    readonly property var current: pages.find(p => p.key === page) || pages[0]
    function open(name: string): bool {
        if (name.length && !pages.some(p => p.key === name)) return false;
        if (name.length) page = name;
        if (visible) raise(); else visible = true;
        return true;
    }
    function close(): void { visible = false; }
    // The window as Hyprland knows it.
    readonly property var toplevel: visible ? Hyprland.toplevels.values.find(t => t.title === "Settings" && t.wayland && t.wayland.appId === "org.quickshell") || null : null
    readonly property string address: toplevel && toplevel.address ? (toplevel.address.startsWith("0x") ? "" : "0x") + toplevel.address : ""
    // Whether the window is on a workspace on screen (a page stops its live readings otherwise).
    readonly property bool onScreen: !!toplevel && !!toplevel.workspace && toplevel.workspace.active
    // The window may sit on another workspace: focusing it goes there.
    function raise(): void {
        if (address) Hyprland.dispatch(Hyprland.usingLua ? "hl.dsp.focus({ window = 'address:" + address + "' })" : "focuswindow address:" + address);
    }
    IpcHandler {
        target: "settings"
        function present(): void { root.open(""); }
        function open(page: string): bool { return root.open(page); }
        function close(): void { root.close(); }
        function inspect(): string { return JSON.stringify({visible: root.visible, page: root.page, pages: root.pages.map(p => p.key), window: root.address, onScreen: root.onScreen}); }
    }
}
