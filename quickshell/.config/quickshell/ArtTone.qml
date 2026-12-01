import QtQuick
import Quickshell
import Quickshell.Io
import "Palette.js" as Palette

// A tone taken from a track's artwork, for whatever shows that track (the media sheet, now
// playing on the bar). scripts/art-tone.py reads the cover (fetched once, then cached) into eight
// colours with the share of the picture each covers; the most colourful, weighed by its share, is
// brought to the palette's media tone's lightness so it reads like the palette's own; a muted cover
// gives a muted tone. Only a grey cover, or none, keeps the palette's tone. Each answer names its cover, so a late one for a track already
// gone is dropped.
Item {
    id: root
    property string source: ""
    property color fallback: Theme.palette.toneMedia
    readonly property color tone: shown
    property color picked: fallback
    property bool found: false
    property color shown: found ? picked : fallback
    Behavior on shown { enabled: !Theme.transitioning; ColorAnimation { duration: 350; easing.type: Easing.OutCubic } }
    property bool pending: false
    onSourceChanged: read()
    Component.onCompleted: read()
    function read(): void {
        if (!source) { found = false; return; }
        if (reader.running) { pending = true; return; }
        reader.command = ["/usr/bin/python3", "-I", Quickshell.shellPath("scripts/art-tone.py"), source];
        reader.running = true;
    }
    Process {
        id: reader
        stdout: StdioCollector {
            onStreamFinished: {
                let answer = null;
                try { answer = JSON.parse(text); } catch (e) {}
                if (answer && answer.url === root.source) root.pick(answer.colors);
            }
        }
        onExited: if (root.pending) { root.pending = false; root.read(); }
    }
    function pick(colors: var): void {
        let best = null, score = 0;
        for (const [hex, share] of colors) {
            const lab = Palette.oklab(Qt.color(hex)), C = Math.hypot(lab[1], lab[2]);
            const s = C * Math.sqrt(share);
            if (C > .02 && s > score) { best = lab; score = s; }
        }
        if (!best) { found = false; return; }
        const ref = Palette.oklab(fallback), C = Math.hypot(best[1], best[2]);
        picked = Palette.oklch(ref[0], Math.min(C, Math.max(Math.hypot(ref[1], ref[2]), .12)), Math.atan2(best[2], best[1]));
        found = true;
    }
}
