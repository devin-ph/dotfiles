import QtQuick
import Quickshell
import Quickshell.Io
import "Palette.js" as Palette

// A tone taken from a track's artwork, for whatever shows that track (the media sheet, Living
// centrepiece wave). scripts/art-tone.py extracts eight dominant cover colours with area shares;
// the strongest chromatic colour is tempered to mineral pigment chroma and solved via
// bidirectional Palette.readableAccent() against the current polarity's Washi/Shoji grounds.
// Re-runs immediately when fallback, polarity, or background changes (Light <-> Dark flips).
Item {
    id: root
    property string source: ""
    property color fallback: Theme.palette.primary
    readonly property color tone: shown
    property color picked: fallback
    property bool found: false
    property color shown: found ? picked : fallback
    property var lastColors: null
    readonly property bool lightPolarity: Theme.isLight
    readonly property color groundBg: Theme.palette.bg
    Behavior on shown { enabled: !Theme.transitioning; ColorAnimation { duration: 350; easing.type: Easing.OutCubic } }
    property bool pending: false

    onSourceChanged: {
        if (!source) { lastColors = null; found = false; }
        read();
    }
    onFallbackChanged: pick()
    onLightPolarityChanged: pick()
    onGroundBgChanged: pick()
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
        if (colors !== undefined) lastColors = colors;
        const list = lastColors;
        if (!list || !list.length) { found = false; return; }
        let best = null, score = 0;
        for (const [hex, share] of list) {
            const lab = Palette.oklab(Qt.color(hex)), C = Math.hypot(lab[1], lab[2]);
            const s = C * Math.sqrt(share);
            if (C > .02 && s > score) { best = lab; score = s; }
        }
        if (!best) { found = false; return; }
        const ref = Palette.oklab(fallback);
        const C = Math.hypot(best[1], best[2]);
        const h = Math.atan2(best[2], best[1]);
        const seed = Palette.oklch(ref[0], Math.min(C, Math.max(Math.hypot(ref[1], ref[2]), .135)), h);
        const grounds = [Theme.palette.bg, Theme.palette.surface, Theme.palette.surfaceAlt];
        picked = Palette.readableAccent(seed, grounds, Theme.polarity);
        found = true;
    }
}
