pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The spectrum of what plays, from cava (cava/bar.conf): six levels, 0..1, low to high
// frequencies. cava runs only while a bar shows it (`askers`, one per screen) and a player plays, so
// nothing reads the audio while it is quiet. Without cava, `available` stays false and the bar
// keeps its plain equalizer; it looks again each time playback starts, so installing cava needs
// no restart.
Singleton {
    id: root
    // The spectra on screen: one per bar whose now-playing button shows.
    property int askers: 0
    readonly property bool wanted: askers > 0
    property bool available: false
    property var levels: [0, 0, 0, 0, 0, 0]
    readonly property bool running: cava.running
    Process {
        id: probe
        command: ["sh", "-c", "command -v cava"]
        running: true
        onExited: code => root.available = code === 0
    }
    Connections {
        target: Media
        function onPlayingChanged(): void { if (Media.playing && !root.available && !probe.running) probe.running = true; }
    }
    Process {
        id: cava
        running: root.available && root.wanted && Media.playing
        command: ["cava", "-p", Quickshell.shellPath("cava/bar.conf")]
        stdout: SplitParser {
            onRead: line => {
                const values = line.split(";").filter(v => v.length).map(v => Math.max(0, Math.min(1, Number(v) / 100)));
                if (values.length) root.levels = values;
            }
        }
        onRunningChanged: if (!running) root.levels = root.levels.map(() => 0)
    }
}
