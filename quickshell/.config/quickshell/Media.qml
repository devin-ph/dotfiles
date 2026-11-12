pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Singleton {
    id: root
    // Only Spotify is followed: browsers and other MPRIS players never reach the bar or the sheet.
    function followed(player: var): bool { return /spotify/i.test(player.dbusName + " " + (player.identity || "")); }
    readonly property var players: Mpris.players.values.filter(p => root.followed(p)).sort((a, b) => a.dbusName.localeCompare(b.dbusName))
    // Every player, browsers included, for the audio sheet's now-playing card (MediaDeck);
    // playerctld only mirrors the others, so it is left out.
    readonly property var allPlayers: Mpris.players.values.filter(p => !/playerctld/i.test(p.dbusName))
        .sort((a, b) => Number(root.followed(b)) - Number(root.followed(a)) || a.dbusName.localeCompare(b.dbusName))
    // A player's name without its vendor: "Mozilla Firefox" → "Firefox".
    function shortName(player: var): string {
        const name = clean(player && player.identity) || String(player && player.dbusName || "").replace(/^org\.mpris\.MediaPlayer2\./, "").split(".")[0];
        const short = name.replace(/^(Mozilla|Google|Microsoft)\s+/i, "");
        return short ? short[0].toUpperCase() + short.slice(1) : "Player";
    }
    // A player's audio streams in the mixer, matched by name: its identity or desktop entry
    // ("zen", "Spotify") against the stream's application name or binary ("Zen", "zen-bin");
    // the D-Bus name ("firefox" for Zen too) only when nothing closer matches.
    function key(text: var): string { return String(text || "").toLowerCase().replace(/[^a-z0-9]/g, "").replace(/bin$/, ""); }
    function streamKeys(node: var): var {
        const props = node && node.properties || {};
        return [props["application.name"], props["application.process.binary"], props["application.id"], node && node.name].map(key).filter(k => k.length >= 3);
    }
    function matches(names: var, node: var): bool {
        const keys = streamKeys(node);
        return names.some(n => keys.some(k => k.includes(n) || n.includes(k)));
    }
    function streamsFor(player: var): var {
        if (!player) return [];
        const own = [player.identity, player.desktopEntry].map(key).filter(k => k.length >= 3);
        const found = Mixer.playback.filter(node => matches(own, node));
        if (found.length) return found;
        const bus = [key(String(player.dbusName || "").replace(/^org\.mpris\.MediaPlayer2\./, "").split(".")[0])].filter(k => k.length >= 3);
        return Mixer.playback.filter(node => matches(bus, node));
    }
    // Browsers re-send their metadata without the length after a seek, and some players report
    // 0 for a moment between tracks; the last length each player gave for its track stands in.
    property var knownLengths: ({})
    // The player that played most recently (started or stopped last while playing): with nothing
    // playing, the media deck shows it.
    property string lastPlayedName: ""
    function trackOf(player: var): string { return player ? player.trackTitle + "|" + player.trackArtist : ""; }
    function lengthOf(player: var): real {
        if (!player) return 0;
        if (player.lengthSupported && player.length > 0) return player.length;
        const known = knownLengths[player.dbusName];
        return known && known.track === trackOf(player) ? known.length : 0;
    }
    Variants {
        model: root.allPlayers
        delegate: QtObject {
            required property var modelData
            readonly property real length: modelData.lengthSupported ? modelData.length : 0
            readonly property string track: root.trackOf(modelData)
            function remember(): void {
                if (length <= 0) return;
                const next = Object.assign({}, root.knownLengths);
                next[modelData.dbusName] = {track: track, length: length};
                root.knownLengths = next;
            }
            readonly property bool playing: modelData.isPlaying
            onPlayingChanged: root.lastPlayedName = modelData.dbusName
            onLengthChanged: remember()
            onTrackChanged: remember()
            Component.onCompleted: { remember(); if (playing) root.lastPlayedName = modelData.dbusName; }
        }
    }
    // Streams that belong to a media player; the mixer's app list leaves them to the deck.
    readonly property var claimedStreams: allPlayers.reduce((all, p) => all.concat(streamsFor(p)), [])
    property string preferredName: ""
    property var barPlayer: null
    readonly property var player: barPlayer || players.find(p => p.dbusName === preferredName) || players[0] || null
    readonly property bool available: player !== null
    readonly property bool playing: !!barPlayer
    // Between tracks a player briefly clears its metadata; the last title and artist stand in.
    property string lastTitle: ""
    property string lastArtist: ""
    readonly property string liveTitle: player ? clean(player.trackTitle) : ""
    readonly property string liveArtist: player ? clean(player.trackArtist) : ""
    onLiveTitleChanged: if (liveTitle.length) lastTitle = liveTitle
    onLiveArtistChanged: if (liveArtist.length || liveTitle.length) lastArtist = liveArtist
    readonly property string barTitle: barPlayer ? clean(barPlayer.trackTitle) || (barPlayer === player ? lastTitle : "") || "Untitled track" : ""
    readonly property string title: available ? liveTitle || lastTitle || "Untitled track" : "No player"
    readonly property string artist: available ? liveArtist || (liveTitle.length ? "" : lastArtist) : ""
    property string lastAlbum: ""
    readonly property string liveAlbum: player ? clean(player.trackAlbum) : ""
    onLiveAlbumChanged: if (liveAlbum.length || liveTitle.length) lastAlbum = liveAlbum
    readonly property string album: available ? liveAlbum || (liveTitle.length ? "" : lastAlbum) : ""
    readonly property string status: !available ? "No media player available" : player.playbackState === MprisPlaybackState.Playing ? "Playing"
        : player.playbackState === MprisPlaybackState.Paused ? "Paused" : "Stopped"
    function candidate(): var {
        const preferred = players.find(p => p.dbusName === preferredName && p.isPlaying);
        return preferred || (players.includes(barPlayer) && barPlayer.isPlaying ? barPlayer : null) || players.find(p => p.isPlaying) || null;
    }
    // Players stop for a moment when they change tracks; the bar only lets go of a player that
    // has stayed stopped, so the now-playing button and the media sheet do not flicker.
    function reconcile(): void {
        const next = candidate();
        if (next || !players.includes(barPlayer)) { letGo.stop(); barPlayer = next; }
        else if (barPlayer && !letGo.running) letGo.start();
    }
    Timer { id: letGo; interval: 1200; onTriggered: root.barPlayer = root.candidate() }
    onPlayersChanged: reconcile()
    onPreferredNameChanged: reconcile()
    Component.onCompleted: reconcile()
    Variants {
        model: root.players
        delegate: Connections {
            required property var modelData
            target: modelData
            function onIsPlayingChanged(): void { root.reconcile(); }
        }
    }
    function clean(text: string): string { return String(text || "").replace(/\s+/g, " ").trim(); }
}
