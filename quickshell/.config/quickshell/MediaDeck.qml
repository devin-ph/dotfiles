pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell
import Quickshell.Services.Mpris

// Now playing on the media sheet: one media player at a time (Spotify, browsers, …), stepped
// through with the arrows under it, a dot per player. For the shown player: its app, the track
// beside its artwork, its position as a thin seek bar with the times beneath, and the transport.
// The artwork, blurred, tints the whole sheet (RightSheet); under the transport, the player's own volume.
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
    // As the media sheet opens (RightSheet): choose by the rules above once, then hold that player,
    // so pausing it never swaps the card to another app that is still playing.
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
    implicitHeight: column.implicitHeight
    visible: players.length > 0
    // Its parts, which the sheet brings in one by one as it opens.
    readonly property var rows: Array.from(column.children)

    Column {
        id: column
        width: parent.width
        spacing: 12

        // The source: the app's icon and name.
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
                Layout.minimumWidth: 0; elide: Text.ElideRight
                role: "label"; strong: true; color: Theme.palette.bright
                text: root.player ? Media.shortName(root.player) : ""
            }
            Item { Layout.fillWidth: true }
            // What Spotify plays next, opposite the app's name, as a card: its cover, title and
            // artist, and the skip glyph that says a click plays it.
            AbstractButton {
                id: upNext
                readonly property var next: root.player && Media.followed(root.player) ? UpNext.next : ({})
                visible: !!next.title
                Layout.maximumWidth: root.width * .62
                implicitWidth: Math.min(Layout.maximumWidth, nextRow.implicitWidth + 14)
                implicitHeight: 44
                hoverEnabled: true
                focusPolicy: Qt.TabFocus
                Keys.forwardTo: root.forward
                Accessible.name: "Up next · " + (next.title || "") + (next.artist ? " · " + next.artist : "")
                onClicked: if (root.player && root.player.canGoNext) root.player.next()
                Spring { id: nextPress; value: 1; target: 1; epsilon: .0005 }
                scale: nextPress.value
                onPressedChanged: nextPress.to(pressed ? .96 : 1, Theme.springs.press)
                background: Rectangle {
                    radius: Theme.cardRadius
                    color: Theme.fade(Theme.palette.text, upNext.down ? .14 : upNext.hovered ? .11 : .06)
                    border.width: upNext.visualFocus ? Theme.focusWidth : 0; border.color: Theme.palette.focus
                    Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
                }
                contentItem: Item {
                    RowLayout {
                        id: nextRow
                        anchors.fill: parent; anchors.leftMargin: 4; anchors.rightMargin: 10
                        spacing: 9
                        Item {
                            Layout.preferredWidth: 36; Layout.preferredHeight: 36
                            Rectangle { anchors.fill: parent; radius: 7; color: Theme.fade(root.accent, .2) }
                            // A mask has to be a layer of its own, or MultiEffect hides the whole image.
                            Rectangle { id: nextMask; anchors.fill: parent; radius: 7; visible: false; layer.enabled: true }
                            Image {
                                anchors.fill: parent
                                source: upNext.next.art || ""; sourceSize.width: 72; sourceSize.height: 72
                                asynchronous: true; fillMode: Image.PreserveAspectCrop; visible: status === Image.Ready
                                layer.enabled: true
                                layer.effect: MultiEffect { maskEnabled: true; maskSource: nextMask; maskThresholdMin: .5; maskSpreadAtMin: 1 }
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true; Layout.minimumWidth: 0
                            spacing: 0
                            UiText {
                                id: nextTitle
                                Layout.fillWidth: true; Layout.minimumWidth: 0
                                text: upNext.next.title || ""; role: "body"; strong: true; elide: Text.ElideRight
                                color: Theme.palette.bright
                            }
                            UiText {
                                id: nextArtist
                                Layout.fillWidth: true; Layout.minimumWidth: 0
                                visible: text.length > 0
                                text: upNext.next.artist || ""; role: "supporting"; elide: Text.ElideRight
                            }
                        }
                        SymbolIcon {
                            Layout.preferredWidth: 14; Layout.preferredHeight: 14
                            name: "media-skip-forward"; filled: true
                            ink: upNext.hovered ? root.accent : Theme.palette.muted
                        }
                    }
                }
                // The full names when the card cuts them.
                Hint { owner: upNext; requested: upNext.hovered && (nextTitle.truncated || nextArtist.truncated); text: "Up next · " + (upNext.next.title || "") + (upNext.next.artist ? "\n" + upNext.next.artist : "") }
            }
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

        // Position: a thin bar with the time played and the time left beneath its two ends. Seeks once
        // the drag ends; a press jumps there.
        Column {
            width: parent.width; spacing: 2
            visible: root.seekable
            ThinBar {
                id: seek
                width: parent.width
                keyScope: root.keyScope
                tone: root.accent
                live: false
                to: Math.max(1, root.length)
                value: root.player ? root.player.position : 0
                Accessible.name: "Playback position · " + root.stamp(shown)
                onMoved: seconds => { if (root.seekable) root.player.position = seconds; }
            }
            Item {
                width: parent.width; height: 14
                UiText { text: root.stamp(seek.shown); numeric: true; role: "supporting" }
                UiText { anchors.right: parent.right; text: "-" + root.stamp(root.length - seek.shown); numeric: true; role: "supporting" }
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
                        PlayMorph { anchors.centerIn: parent; width: 20; height: 20; playing: root.playing; ink: Theme.palette.onAccent }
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

        // The player's own volume: its audio stream, which is the volume in the player's own window
        // (Spotify's slider moves with it). The speaker mutes.
        RowLayout {
            id: volumeRow
            readonly property var stream: Media.streamsFor(root.player)[0] || null
            width: parent.width; spacing: 6
            visible: !!stream && Mixer.available(stream)
            ControlButton {
                Layout.leftMargin: -6
                implicitWidth: 28; implicitHeight: 28; compact: true
                Keys.forwardTo: root.forward
                readonly property bool muted: !!volumeRow.stream && Mixer.muted(volumeRow.stream)
                symbol: muted ? "local/speaker-slash" : Mixer.volume(volumeRow.stream) < 50 ? "local/speaker-low" : "local/speaker-high"
                ink: Theme.palette.muted
                Accessible.name: muted ? "Unmute" : "Mute"
                onClicked: if (volumeRow.stream) Mixer.toggleMute(volumeRow.stream)
            }
            ThinBar {
                Layout.fillWidth: true
                keyScope: root.keyScope
                tone: root.accent
                to: 100
                value: volumeRow.stream ? Mixer.volume(volumeRow.stream) : 0
                muted: !!volumeRow.stream && Mixer.muted(volumeRow.stream)
                Accessible.name: "Volume · " + Math.round(shown) + "%"
                onMoved: value => { if (volumeRow.stream) Mixer.setVolume(volumeRow.stream, Math.round(value)); }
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
