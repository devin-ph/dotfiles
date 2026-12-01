pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// What Spotify plays next, for the media deck's first row: {title, artist, art}, or {} when nothing
// follows or Spotify is not reachable. Read through Spotify's local debugging port
// (scripts/spotify-next.py) as each track starts and as the media sheet opens; nothing leaves the machine.
Singleton {
    id: root
    property var next: ({})
    function ask(): void { if (!look.running) look.running = true; else again.restart(); }
    Process {
        id: look
        command: ["/usr/bin/python3", "-I", Quickshell.shellPath("scripts/spotify-next.py")]
        stdout: StdioCollector {
            onStreamFinished: { try { const v = JSON.parse(text); root.next = v && v.title ? v : {}; } catch (e) { root.next = {}; } }
        }
    }
    Timer { id: again; interval: 400; onTriggered: root.ask() }
    // The next cover's colours, worked out ahead (ArtTone), so the media tone turns with the track.
    Process { id: warm }
    onNextChanged: if (next.art && !warm.running) { warm.command = ["/usr/bin/python3", "-I", Quickshell.shellPath("scripts/art-tone.py"), next.art]; warm.running = true; }
    // The queue moves with each track; Spotify needs a moment to update it.
    readonly property string track: Media.barPlayer ? Media.trackOf(Media.barPlayer) : ""
    onTrackChanged: later.restart()
    Timer { id: later; interval: 800; onTriggered: root.ask() }
}
