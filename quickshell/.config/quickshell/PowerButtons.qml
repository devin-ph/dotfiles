pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Services.UPower

// What the power button and closing the lid do, chosen on the Power page and saved (statePath
// power-buttons.json). logind does both by itself: the button powers off, the lid sleeps (not
// with another screen plugged in). While a choice differs from that, the UI host takes the event
// from logind with an inhibitor and acts itself, as GNOME does; Hyprland's binds (hypr/keybinds.lua)
// pass both on through the `power` IPC target. Without the UI host its inhibitors are gone and
// logind acts as it always has.
Singleton {
    id: root
    readonly property var buttonChoices: [
        {key: "menu", label: "Power menu"}, {key: "sleep", label: "Sleep"}, {key: "poweroff", label: "Power off"}, {key: "nothing", label: "Do nothing"}]
    readonly property var lidChoices: [{key: "sleep", label: "Sleep"}, {key: "lock", label: "Lock"}, {key: "nothing", label: "Do nothing"}]
    property string button: "menu"
    property string lidPlugged: "sleep"
    property string lidBattery: "sleep"
    readonly property string lid: UPower.onBattery ? lidBattery : lidPlugged
    function choose(name: string, key: string): void {
        root[name] = key;
        saved.setText(JSON.stringify({button: button, lidPlugged: lidPlugged, lidBattery: lidBattery}) + "\n");
    }
    FileView {
        id: saved
        path: Quickshell.statePath("power-buttons.json")
        blockLoading: true
        printErrors: false
        atomicWrites: true
        onLoaded: {
            try {
                const choice = JSON.parse(text());
                if (root.buttonChoices.some(c => c.key === choice.button)) root.button = choice.button;
                if (root.lidChoices.some(c => c.key === choice.lidPlugged)) root.lidPlugged = choice.lidPlugged;
                if (root.lidChoices.some(c => c.key === choice.lidBattery)) root.lidBattery = choice.lidBattery;
            } catch (e) {}
        }
    }
    Inhibitor { what: "handle-power-key"; why: "Settings › Power chooses what the power button does"; active: root.button !== "poweroff" }
    // Released as the lid's choice turns to Sleep (unplugged in a bag): logind then sleeps by itself.
    Inhibitor { what: "handle-lid-switch"; why: "Settings › Power chooses what closing the lid does"; active: root.lid !== "sleep" }

    // The power button. On the lock screen the Power menu has nowhere to show: it does nothing there.
    function pressed(): void {
        if (button === "sleep") Power.sleep();
        else if (button === "menu" && !lockCheck.running) lockCheck.running = true;
    }
    Process {
        id: lockCheck
        command: ["pidof", "-q", "hyprlock"]
        onExited: code => { if (code !== 0) Power.toggle(null); }
    }

    // The lid. Lock or Do nothing turn the screen off while it is closed; with another screen
    // plugged in, nothing happens, as logind would have it.
    property bool lidClosed: false
    property bool screenOff: false
    function lidSwitched(closed: bool): void {
        lidClosed = closed;
        if (!closed) { if (screenOff) setScreen(true); return; }
        if (lid === "sleep" || Hyprland.monitors.values.length > 1) return;
        if (lid === "lock") Power.lock();
        // After hyprlock has taken its screenshot of the screen.
        darken.restart();
    }
    Timer { id: darken; interval: 1500; onTriggered: if (root.lidClosed) root.setScreen(false) }
    function setScreen(on: bool): void {
        screenOff = !on;
        const action = on ? "on" : "off";
        Hyprland.dispatch(Hyprland.usingLua ? "hl.dsp.dpms({ action = \"" + action + "\" })" : "dpms " + action);
    }
}
