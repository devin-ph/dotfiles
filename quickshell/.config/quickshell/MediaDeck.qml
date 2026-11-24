pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Services.Mpris

// Now playing at the top of the media & audio sheet: one media player at a time (Spotify,
// browsers, …), stepped through with the arrows under it, a dot per player. For the shown
// player: its app and state (with the bar's equalizer), artwork tinting the card, the track,
// its position, the transport, and the volume of the app's own audio stream.
// The choice is the sheet's own; it does not move the bar's now-playing button (Media.player).
Item {
    id: root
    property Item keyScope: null
    readonly property var forward: keyScope ? [keyScope] : []
    readonly property var players: Media.allPlayers
    // The sheet's tone (Theme.toneFor), as the mixer's sliders; it follows the palette live.
    readonly property color accent: Theme.toneFor(root)
    // The player picked with the arrows; until then (each time the sheet opens) and once it
    // goes, a playing one leads (Media.allPlayers lists Spotify first, so of several playing
    // players Spotify wins); with none playing, the one that played last.
    property string chosenName: ""
    readonly property var player: players.find(p => p.dbusName === chosenName)
        || players.find(p => p.isPlaying) || players.find(p => p.dbusName === Media.lastPlayedName)
        || players[0] || null
    readonly property int index: players.indexOf(player)
    // Which way the last step went, for the slide.
    property int direction: 1
    function go(step: int): void {
        if (players.length < 2) return;
        direction = step;
        chosenName = players[(Math.max(0, index) + step + players.length) % players.length].dbusName;
    }
    // As the sheet opens: choose by the rules above once, then hold that player, so pausing it
    // never swaps the card to another app that is still playing.
    function reset(): void { chosenName = ""; chosenName = player ? player.dbusName : ""; }
    Component.onCompleted: reset()
    // A player chosen by the rules (none was held, or the held one went) is held from then on.
    function hold(): void { if (player && !players.some(p => p.dbusName === chosenName)) chosenName = player.dbusName; }
    onPlayerChanged: {
        if (!player) return;
        Qt.callLater(root.hold);
        slide.stop(); slide.start();
    }

    readonly property string art: player ? player.trackArtUrl : ""
    readonly property bool playing: !!player && player.isPlaying
    // Survives a browser dropping the length after a seek (Media.lengthOf).
    readonly property real length: Media.lengthOf(player)
    readonly property bool seekable: !!player && player.canSeek && player.positionSupported && length > 0
    readonly property bool canShuffle: !!player && player.canControl && player.shuffleSupported
    readonly property bool canLoop: !!player && player.canControl && player.loopSupported
    readonly property int loopState: canLoop ? player.loopState : MprisLoopState.None
    // The app's audio streams (a browser may hold several); the volume shown is the first's.
    readonly property var streams: Media.streamsFor(player)
    readonly property var stream: streams.length ? streams[0] : null
    readonly property bool streamMuted: Mixer.muted(stream)
    function stamp(value: real): string {
        const seconds = Math.max(0, Math.floor(value));
        const h = Math.floor(seconds / 3600), m = Math.floor(seconds % 3600 / 60), s = String(seconds % 60).padStart(2, "0");
        return h > 0 ? h + ":" + String(m).padStart(2, "0") + ":" + s : m + ":" + s;
    }
    function appIcon(player: var): string {
        if (!player) return "";
        const entry = DesktopEntries.heuristicLookup(player.desktopEntry || player.identity || "");
        return entry && entry.icon ? Quickshell.iconPath(entry.icon, true) : "";
    }

    width: parent ? parent.width : 0
    implicitHeight: column.implicitHeight + 28
    visible: players.length > 0

    // The card: a soft layer whose artwork, heavily blurred, tints it (as the bar's sheet did).
    Rectangle {
        id: base
        anchors.fill: parent
        radius: Theme.cardRadius
        color: Theme.palette.card
        border.width: 1
        border.color: Theme.fade(Theme.palette.text, .05)
    }
    Item {
        anchors.fill: parent
        opacity: ambient.ready ? .45 : 0
        Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true; maskSource: cardMask
            blurEnabled: true; blur: 1; blurMax: 64; saturation: .3
            autoPaddingEnabled: false
        }
        CoverArt { id: ambient; anchors.fill: parent; anchors.margins: -40; source: root.art; sourceSize: 128 }
    }
    Rectangle { id: cardMask; anchors.fill: parent; radius: base.radius; visible: false; layer.enabled: true }
    // A wash of the media tone along the top edge.
    Rectangle {
        anchors.fill: parent; radius: base.radius
        gradient: Gradient {
            GradientStop { position: 0; color: Theme.fade(root.accent, .10) }
            GradientStop { position: .6; color: "transparent" }
        }
    }

    Column {
        id: column
        x: 14; y: 14; width: parent.width - 28
        spacing: 12

        // The source: the app's icon, its name and state, and the equalizer while it plays.
        RowLayout {
            width: parent.width; spacing: 8
            Item {
                Layout.preferredWidth: 18; Layout.preferredHeight: 18
                Image {
                    id: appImage
                    anchors.fill: parent
                    sourceSize.width: 36; sourceSize.height: 36
                    source: root.appIcon(root.player); asynchronous: true
                    visible: status === Image.Ready
                }
                SymbolIcon { anchors.fill: parent; visible: !appImage.visible; name: "audio-x-generic"; category: "mimetypes"; ink: root.accent }
            }
            UiText {
                Layout.fillWidth: true; Layout.minimumWidth: 0; elide: Text.ElideRight
                role: "label"; strong: true; color: Theme.palette.bright
                text: root.player ? Media.shortName(root.player) : ""
            }
            UiText {
                role: "supporting"
                color: root.playing ? root.accent : Theme.palette.muted
                text: !root.player ? "" : root.playing ? "Playing" : root.player.playbackState === MprisPlaybackState.Paused ? "Paused" : "Stopped"
            }
            Equalizer { Layout.alignment: Qt.AlignVCenter; playing: root.playing; color: root.accent; scaleFactor: .8; visible: root.playing }
        }

        // The track: artwork beside its title, artist and album. Slides in from the side the
        // arrows step toward.
        Item {
            id: track
            width: parent.width; height: trackRow.implicitHeight
            clip: true
            RowLayout {
                id: trackRow
                width: parent.width; spacing: 14
                Item {
                    Layout.preferredWidth: 84; Layout.preferredHeight: 84
                    RectangularShadow { anchors.fill: parent; radius: 12; blur: 16; offset.y: 4; color: Theme.palette.shadow; visible: cover.ready }
                    Rectangle {
                        anchors.fill: parent; radius: 12
                        color: Theme.fade(root.accent, .14)
                        SymbolIcon { anchors.centerIn: parent; width: 30; height: 30; name: "audio-x-generic"; category: "mimetypes"; ink: root.accent; visible: !cover.ready }
                    }
                    CoverArt { id: cover; anchors.fill: parent; source: root.art; sourceSize: 192; visible: false; layer.enabled: true }
                    MultiEffect {
                        anchors.fill: parent; source: cover
                        opacity: cover.ready ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }
                        maskEnabled: true; maskSource: coverMask
                    }
                    Rectangle { id: coverMask; anchors.fill: parent; radius: 12; visible: false; layer.enabled: true }
                }
                Column {
                    Layout.fillWidth: true; Layout.minimumWidth: 0; Layout.alignment: Qt.AlignVCenter
                    spacing: 3
                    UiText {
                        width: parent.width; role: "title"; face: "display"; font.pixelSize: 17
                        color: Theme.palette.bright; wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
                        text: root.player ? Media.clean(root.player.trackTitle) || "Untitled track" : ""
                    }
                    UiText {
                        width: parent.width; role: "label"; color: root.accent; elide: Text.ElideRight
                        text: root.player ? Media.clean(root.player.trackArtist) : ""
                        visible: text.length > 0
                    }
                    UiText {
                        width: parent.width; role: "supporting"; elide: Text.ElideRight
                        text: root.player ? Media.clean(root.player.trackAlbum) : ""
                        visible: text.length > 0
                    }
                }
            }
            ParallelAnimation {
                id: slide
                NumberAnimation { target: trackRow; property: "x"; from: root.direction * 36; to: 0; duration: Theme.motionPopup + 80; easing.type: Easing.OutQuint }
                NumberAnimation { target: trackRow; property: "opacity"; from: 0; to: 1; duration: Theme.motionPopup + 80; easing.type: Easing.OutCubic }
            }
        }

        // Position: a thin seek bar with the elapsed and total time beneath.
        Column {
            width: parent.width; spacing: 0
            visible: root.seekable
            ControlSlider {
                id: seek
                width: parent.width; implicitHeight: 20
                Keys.forwardTo: root.forward
                enabled: root.seekable
                grooveHeight: 4; liveCommit: false
                accent: root.accent
                from: 0; to: Math.max(1, root.length)
                level: root.player ? root.player.position : 0
                context: root.player ? root.player.dbusName + ":" + root.player.uniqueId : ""
                Accessible.name: "Playback position"
                onCommitted: (seconds, originalContext) => { if (originalContext === seek.context && root.seekable) root.player.position = seconds; }
            }
            RowLayout {
                width: parent.width
                UiText { Layout.fillWidth: true; numeric: true; role: "supporting"; text: root.stamp(seek.pressed ? seek.value : root.player ? root.player.position : 0) }
                UiText { numeric: true; role: "supporting"; text: "-" + root.stamp(root.length - (seek.pressed ? seek.value : root.player ? root.player.position : 0)) }
            }
        }

        // Transport: shuffle and repeat flank previous, play/pause and next.
        Item {
            width: parent.width; height: 48
            ControlButton {
                anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter
                Keys.forwardTo: root.forward
                implicitWidth: 34; implicitHeight: 34
                visible: root.canShuffle
                symbol: "local/shuffle"; accent: root.accent; selected: root.canShuffle && root.player.shuffle
                ink: selected ? root.accent : Theme.palette.muted
                Accessible.name: "Shuffle · " + (selected ? "on" : "off")
                onClicked: root.player.shuffle = !root.player.shuffle
                Rectangle { width: 4; height: 4; radius: 2; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 2; color: root.accent; visible: parent.selected }
            }
            Row {
                anchors.centerIn: parent
                spacing: 14
                ControlButton {
                    anchors.verticalCenter: parent.verticalCenter
                    Keys.forwardTo: root.forward
                    implicitWidth: 38; implicitHeight: 38
                    symbol: "media-skip-backward"; category: "actions"; accent: root.accent
                    enabled: !!root.player && root.player.canGoPrevious
                    Accessible.name: "Previous track"
                    onClicked: root.player.previous()
                }
                AbstractButton {
                    id: playButton
                    anchors.verticalCenter: parent.verticalCenter
                    implicitWidth: 48; implicitHeight: 48
                    focusPolicy: Qt.TabFocus
                    Keys.forwardTo: root.forward
                    enabled: !!root.player && root.player.canTogglePlaying
                    hoverEnabled: true
                    opacity: enabled ? 1 : Theme.disabledOpacity
                    Accessible.name: root.playing ? "Pause" : "Play"
                    onClicked: root.player.togglePlaying()
                    scale: down ? .94 : hovered ? 1.05 : 1
                    Behavior on scale { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
                    background: Rectangle {
                        radius: width / 2; color: root.accent
                        border.width: playButton.visualFocus ? Theme.focusWidth : 0; border.color: Theme.palette.focus
                    }
                    contentItem: Item {
                        SymbolIcon {
                            anchors.centerIn: parent; width: 18; height: 18; category: "actions"
                            name: root.playing ? "media-playback-pause" : "media-playback-start"
                            ink: Theme.palette.onAccent; filled: true
                        }
                    }
                }
                ControlButton {
                    anchors.verticalCenter: parent.verticalCenter
                    Keys.forwardTo: root.forward
                    implicitWidth: 38; implicitHeight: 38
                    symbol: "media-skip-forward"; category: "actions"; accent: root.accent
                    enabled: !!root.player && root.player.canGoNext
                    Accessible.name: "Next track"
                    onClicked: root.player.next()
                }
            }
            ControlButton {
                readonly property bool on: root.loopState !== MprisLoopState.None
                anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
                Keys.forwardTo: root.forward
                implicitWidth: 34; implicitHeight: 34
                visible: root.canLoop
                symbol: root.loopState === MprisLoopState.Track ? "local/repeat-once" : "local/repeat"
                accent: root.accent; selected: on
                ink: on ? root.accent : Theme.palette.muted
                Accessible.name: "Repeat · " + (root.loopState === MprisLoopState.Track ? "track" : on ? "all" : "off")
                // Off → all (playlist) → one (track) → off, as Spotify cycles.
                onClicked: root.player.loopState = root.player.loopState === MprisLoopState.None ? MprisLoopState.Playlist
                    : root.player.loopState === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
                Rectangle { width: 4; height: 4; radius: 2; anchors.horizontalCenter: parent.horizontalCenter; y: parent.height - 2; color: root.accent; visible: parent.selected }
            }
        }

        // The app's own volume, on its audio stream(s) in the mixer.
        RowLayout {
            width: parent.width; spacing: Theme.gap
            ControlButton {
                Keys.forwardTo: root.forward
                implicitWidth: 30; implicitHeight: 30; compact: true
                enabled: Mixer.available(root.stream)
                symbol: root.streamMuted ? "audio-volume-muted" : "audio-volume-high"
                ink: root.streamMuted ? Theme.palette.critical : Theme.palette.text
                accent: root.streamMuted ? Theme.palette.critical : root.accent
                selected: root.streamMuted
                hint: root.player ? (root.streamMuted ? "Unmute " : "Mute ") + Media.shortName(root.player) : ""
                Accessible.name: hint
                onClicked: { const mute = !root.streamMuted; root.streams.forEach(s => Mixer.setMuted(s, mute)); }
            }
            ControlSlider {
                id: appVolume
                Layout.fillWidth: true; implicitHeight: 26
                Keys.forwardTo: root.forward
                enabled: Mixer.available(root.stream)
                accent: root.streamMuted ? Theme.palette.muted : root.accent
                level: Math.min(100, Mixer.volume(root.stream))
                context: root.player ? root.player.dbusName : ""
                Accessible.name: (root.player ? Media.shortName(root.player) : "App") + " volume"
                onCommitted: (percent, originalContext) => { if (originalContext === appVolume.context) root.streams.forEach(s => Mixer.setVolume(s, percent)); }
            }
            UiText {
                Layout.preferredWidth: 38; horizontalAlignment: Text.AlignRight
                role: "label"; numeric: true
                color: Mixer.available(root.stream) ? Theme.palette.bright : Theme.palette.muted
                text: Mixer.available(root.stream) ? Math.round(appVolume.pressed ? appVolume.value : Mixer.volume(root.stream)) + "%" : "—"
            }
        }

        // Stepping between players: arrows either side of a dot per player.
        RowLayout {
            width: parent.width; spacing: 0
            visible: root.players.length > 1
            ControlButton {
                Keys.forwardTo: root.forward
                implicitWidth: 28; implicitHeight: 28; compact: true
                symbol: "local/caret-left"; accent: root.accent
                hint: "Previous player"
                Accessible.name: hint
                onClicked: root.go(-1)
            }
            Item {
                Layout.fillWidth: true; implicitHeight: 28
                Row {
                    anchors.centerIn: parent
                    spacing: 6
                    Repeater {
                        model: root.players.length
                        delegate: Rectangle {
                            id: dot
                            required property int index
                            readonly property bool current: index === root.index
                            readonly property var dotPlayer: root.players[index] || null
                            anchors.verticalCenter: parent.verticalCenter
                            width: current ? 18 : 6; height: 6; radius: 3
                            color: current ? root.accent : Theme.fade(Theme.palette.text, dotPlayer && dotPlayer.isPlaying ? .45 : .2)
                            Behavior on width { NumberAnimation { duration: Theme.motionPopup; easing.type: Easing.OutQuint } }
                            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
                            MouseArea {
                                anchors.fill: parent; anchors.margins: -5
                                cursorShape: Qt.PointingHandCursor
                                onClicked: { if (dot.index !== root.index) root.go(dot.index - root.index); }
                            }
                        }
                    }
                }
            }
            ControlButton {
                Keys.forwardTo: root.forward
                implicitWidth: 28; implicitHeight: 28; compact: true
                symbol: "local/caret-right"; accent: root.accent
                hint: "Next player"
                Accessible.name: hint
                onClicked: root.go(1)
            }
        }
    }
    // Scrolling sideways over the card steps between players too.
    WheelHandler {
        acceptedDevices: PointerDevice.TouchPad
        orientation: Qt.Horizontal
        property real travel: 0
        onWheel: event => {
            travel += event.angleDelta.x;
            if (Math.abs(travel) >= 120) { root.go(travel > 0 ? -1 : 1); travel = 0; }
        }
    }
    Timer { interval: 1000; repeat: true; running: root.visible && root.seekable && root.playing; onTriggered: if (root.player) root.player.positionChanged() }
}
