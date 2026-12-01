pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects

// The media sheet's lyrics for the deck's player (Lyrics). Synced lyrics follow the song: the
// line being sung is bright, the others dimmed (those already sung more so), and the view glides
// on a spring to keep it in reading position; a click on a line seeks there. A pause long enough
// to notice (an intro, a solo) shows as three breathing dots. Scrolling by hand stops the
// following for a few seconds. Plain lyrics (no timestamps) just scroll. With neither, nothing
// shows and the sheet keeps only the deck.
Item {
    id: root
    property var player: null
    readonly property var result: Lyrics.resultFor(player)
    readonly property bool synced: !!result && result.kind === "synced"
    readonly property bool plain: !!result && result.kind === "plain"
    readonly property var lines: synced || plain ? result.lines : []
    readonly property bool shown: lines.length > 0
    readonly property bool canSeek: synced && !!player && player.canSeek && player.positionSupported
    // The line being sung, or -1 before the first.
    property int current: -1
    property bool following: true
    // Lines turn a moment early: the eye expects the words with the voice, not after it.
    readonly property real lead: .2
    implicitHeight: shown ? 200 : 0

    // Asked for once the track's metadata settles, whichever player the deck shows.
    readonly property string trackKey: Lyrics.keyOf(Lyrics.trackOf(player))
    onTrackKeyChanged: { current = -1; ask.restart(); }
    Component.onCompleted: ask.restart()
    Timer { id: ask; interval: 300; onTriggered: Lyrics.want(root.player) }

    onLinesChanged: { current = -1; following = true; Qt.callLater(() => root.sync(true)); }
    function lineAt(seconds: real): int {
        let found = -1;
        for (let i = 0; i < lines.length; ++i) {
            if (lines[i].t > seconds) break;
            found = i;
        }
        return found;
    }
    function sync(instant: bool): void {
        if (!synced || !player) return;
        const next = lineAt(player.position + lead);
        if (next !== current || instant) { current = next; follow(instant); }
    }
    // Where the view rests: the current line a little above the middle, within the content.
    function restingY(): real {
        const line = current >= 0 ? repeater.itemAt(current) : null;
        const wanted = line ? line.y + line.height / 2 - view.height * .4 : 0;
        return Math.max(0, Math.min(wanted, view.contentHeight - view.height));
    }
    function follow(instant: bool): void {
        if (!following) return;
        if (instant) scroll.jump(restingY()); else scroll.to(restingY(), Theme.springs.panel);
    }
    function seek(seconds: real): void {
        if (!canSeek) return;
        player.position = seconds;
        following = true; resume.stop();
        scroll.jump(view.contentY);
        sync(false);
    }
    Timer {
        interval: 100; repeat: true
        running: root.synced && root.visible && !!root.player && root.player.isPlaying
        onTriggered: root.sync(false)
    }
    Connections {
        target: root.player
        // A seek (here or in the player) moves the lines at once.
        function onPositionChanged(): void { root.sync(false); }
    }
    Spring { id: scroll; epsilon: .3 }
    Binding { target: view; property: "contentY"; value: scroll.value; when: root.following; restoreMode: Binding.RestoreNone }
    Timer {
        id: resume
        interval: 3500
        onTriggered: { scroll.jump(view.contentY); root.following = true; root.follow(false); }
    }

    Item {
        id: frame
        anchors.fill: parent
        visible: root.shown
        // Soft edges where lines scroll out of view.
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true; maskSource: fadeMask
            maskThresholdMin: .5; maskSpreadAtMin: 1
        }
        Flickable {
            id: view
            anchors.fill: parent
            contentWidth: width; contentHeight: column.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            // The lines are laid out after they arrive (and again at a new width): place the view then.
            onContentHeightChanged: if (root.following) root.follow(true)
            onMovementStarted: { root.following = false; resume.restart(); }
            onMovementEnded: resume.restart()
            Column {
                id: column
                width: view.width
                // Room above the first line and below the last, so either can reach reading position.
                topPadding: 18; bottomPadding: 44
                Repeater {
                    id: repeater
                    model: root.lines
                    delegate: Item {
                        id: line
                        required property var modelData
                        required property int index
                        readonly property bool isBreak: !modelData.text.length
                        readonly property bool now: root.synced && index === root.current
                        readonly property bool sung: root.synced && index < root.current
                        width: column.width
                        height: isBreak ? (root.synced ? 30 : 12) : words.implicitHeight + 10
                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.controlRadius
                            color: Theme.fade(Theme.palette.text, pointer.containsMouse && root.canSeek && !line.isBreak ? Theme.hoverAlpha : 0)
                            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
                        }
                        UiText {
                            id: words
                            visible: !line.isBreak
                            x: 8; y: 5; width: parent.width - 16
                            text: line.modelData.text
                            role: "title"; face: "display"; font.pixelSize: 16
                            wrapMode: Text.Wrap
                            color: Theme.palette.bright
                            opacity: !root.synced ? .82 : line.now ? 1 : line.sung ? .26 : .44
                            transformOrigin: Item.Left
                            scale: !root.synced || line.now ? 1 : .9
                            Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                            Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
                        }
                        // A pause: three dots that breathe while it lasts.
                        Row {
                            visible: line.isBreak && root.synced
                            x: 10; anchors.verticalCenter: parent.verticalCenter
                            spacing: 6
                            opacity: line.now ? 1 : .3
                            Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                            Repeater {
                                model: 3
                                delegate: Rectangle {
                                    id: dot
                                    required property int index
                                    width: 7; height: 7; radius: 3.5
                                    color: Theme.palette.bright
                                    SequentialAnimation on scale {
                                        running: line.now && line.visible && !!root.player && root.player.isPlaying
                                        loops: Animation.Infinite
                                        alwaysRunToEnd: true
                                        PauseAnimation { duration: dot.index * 160 }
                                        NumberAnimation { from: 1; to: 1.35; duration: 520; easing.type: Easing.InOutSine }
                                        NumberAnimation { to: 1; duration: 520; easing.type: Easing.InOutSine }
                                        PauseAnimation { duration: (2 - dot.index) * 160 }
                                    }
                                }
                            }
                        }
                        MouseArea {
                            id: pointer
                            anchors.fill: parent
                            enabled: root.canSeek && !line.isBreak
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.seek(line.modelData.t)
                        }
                    }
                }
            }
        }
    }
    Rectangle {
        id: fadeMask
        width: frame.width; height: frame.height
        visible: false; layer.enabled: true
        readonly property real edge: Math.min(.2, 22 / Math.max(1, height))
        gradient: Gradient {
            GradientStop { position: 0; color: Qt.rgba(0, 0, 0, view.contentY > 1 ? 0 : 1) }
            GradientStop { position: fadeMask.edge; color: "black" }
            GradientStop { position: 1 - fadeMask.edge; color: "black" }
            GradientStop { position: 1; color: Qt.rgba(0, 0, 0, view.contentY < view.contentHeight - view.height - 1 ? 0 : 1) }
        }
    }
}
