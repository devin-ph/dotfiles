pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Night light: the screen's colours warmed to about 4500 K by hyprsunset, which runs only while
// it is on (stopping it puts the colours back). No warmth to set and no schedule. The choice is
// saved (statePath night-light.json) and comes back at the next login. Without hyprsunset it
// stays unavailable and nothing offers it.
Singleton {
    id: root
    readonly property int temperature: 4500
    property bool available: false
    property bool on: false
    function set(value: bool): void { on = value; saved.setText(JSON.stringify({on: value}) + "\n"); }
    function toggle(): void { set(!on); }
    Process {
        command: ["sh", "-c", "command -v hyprsunset"]
        running: true
        onExited: code => root.available = code === 0
    }
    FileView {
        id: saved
        path: Quickshell.statePath("night-light.json")
        blockLoading: true
        printErrors: false
        atomicWrites: true
        onLoaded: { try { root.on = JSON.parse(text()).on === true; } catch (e) {} }
    }
    Process {
        running: root.available && root.on
        command: ["hyprsunset", "-t", String(root.temperature)]
    }
}
