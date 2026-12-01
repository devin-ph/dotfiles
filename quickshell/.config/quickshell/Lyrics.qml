pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// Lyrics for the media sheet, from LRCLIB through scripts/lyrics.py (which caches every answer on
// disk). A track is asked once its title and length are known; the bar's player (Spotify) is
// asked as each new track starts, so its lyrics are ready when the sheet opens, and any other
// player only when the sheet shows it. Browser players are looked up loosely (lyrics.py --loose).
// A result: {kind: "synced" | "plain" | "instrumental" | "none" | "error", lines: [...]}, or
// {kind: "loading"} while it is asked.
Singleton {
    id: root
    property var results: ({})
    // Tracks waiting their turn: one lookup runs at a time.
    property var queue: []
    property var asking: null
    // What the lookup sends: only the track's own metadata.
    function trackOf(player: var): var {
        if (!player) return null;
        const title = Media.clean(player.trackTitle);
        const length = Media.lengthOf(player);
        if (!title.length || !(length > 0)) return null;
        return {title: title, artist: Media.clean(player.trackArtist), album: Media.clean(player.trackAlbum),
            duration: Math.round(length), loose: !Media.followed(player)};
    }
    function keyOf(track: var): string {
        return track ? [track.title, track.artist, track.album, track.duration, track.loose].join("\n") : "";
    }
    function resultFor(player: var): var {
        const key = keyOf(trackOf(player));
        return key.length ? results[key] || null : null;
    }
    function want(player: var): void {
        const track = trackOf(player);
        const key = keyOf(track);
        if (!key.length) return;
        const known = results[key];
        // An error (offline) is asked again the next time the track is wanted.
        if (known && known.kind !== "error") return;
        if (queue.some(t => keyOf(t) === key) || (asking && keyOf(asking) === key)) return;
        store(key, {kind: "loading", lines: []});
        queue = queue.concat([track]);
        next();
    }
    function store(key: string, result: var): void {
        const next = Object.assign({}, results);
        next[key] = result;
        // Only the last few tracks are kept in memory; the disk cache keeps the rest.
        const keys = Object.keys(next);
        if (keys.length > 40) delete next[keys[0]];
        results = next;
    }
    function next(): void {
        if (lookup.running || !queue.length) return;
        asking = queue[0];
        queue = queue.slice(1);
        lookup.command = ["/usr/bin/python3", Quickshell.shellPath("scripts/lyrics.py"), "--title", asking.title, "--artist", asking.artist,
            "--album", asking.album, "--duration", String(asking.duration)].concat(asking.loose ? ["--loose"] : []);
        lookup.running = true;
    }
    function settle(result: var): void {
        if (!asking) return;
        store(keyOf(asking), result);
        asking = null;
        Qt.callLater(next);
    }
    Process {
        id: lookup
        stdout: StdioCollector {
            onStreamFinished: {
                let result = {kind: "error", lines: []};
                try {
                    const parsed = JSON.parse(text);
                    result = {kind: parsed.kind || "error", lines: parsed.lines || []};
                } catch (e) {}
                root.settle(result);
            }
        }
        // A lookup that ended without an answer (killed, crashed) counts as an error; one that
        // answered has already moved on, maybe to the next track, which this must not touch.
        onExited: {
            const track = root.asking;
            Qt.callLater(() => { if (track && root.asking === track) root.settle({kind: "error", lines: []}); });
        }
    }
    // Metadata arrives in parts (the title, then the length); settle before asking.
    readonly property string barKey: keyOf(trackOf(Media.barPlayer))
    onBarKeyChanged: prefetch.restart()
    Timer { id: prefetch; interval: 400; onTriggered: root.want(Media.barPlayer) }
}
