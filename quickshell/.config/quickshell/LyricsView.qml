pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Effects

// The media sheet's lyrics for the deck's player (Lyrics). Synced lyrics follow the song: the
// line being sung is bright, the others dimmed (those already sung more so), and the view glides
// on a spring to keep it in reading position; a click on a line seeks there. A pause long enough
// to notice (an intro, a solo) shows as three breathing dots. Scrolling by hand stops the
// following: the line being sung, once out of view, waits at the edge it went past and leads back
// on a click; the view also returns by itself a few seconds after the pointer leaves. Plain lyrics (no timestamps) just scroll. With neither, nothing
// shows and the sheet keeps only the deck.
Item {
    id: root
    property var player: null
    readonly property var result: Lyrics.resultFor(player)
    readonly property bool synced: !!result && result.kind === "synced"
    readonly property bool plain: !!result && result.kind === "plain"
    readonly property bool loading: !!player && trackKey.length > 0 && (!result || result.kind === "loading")
    readonly property bool instrumental: !!result && result.kind === "instrumental"
    readonly property var lines: synced || plain ? result.lines : []
    readonly property bool shown: lines.length > 0
    readonly property bool hasLyrics: shown
    readonly property bool canSeek: synced && !!player && player.canSeek && player.positionSupported
    // The line being sung, or -1 before the first.
    property int current: -1
    property bool following: true
    // Lines turn a moment early: the eye expects the words with the voice, not after it.
    readonly property real lead: .2
    // About four editorial serif lines: the active line with calm context above and below.
    implicitHeight: shown ? 148 : 0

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
        if (instant) scroll.jump(restingY()); else scroll.to(restingY(), Theme.springs.glide);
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
    // Back to the line being sung: from its pinned copy, or a moment after a hand scroll once the
    // pointer has left the lyrics (while it rests on them, they are being read).
    function resumeNow(): void {
        resume.stop();
        scroll.jump(view.contentY);
        following = true;
        follow(false);
    }
    Timer {
        id: resume
        interval: 3500
        onTriggered: if (reading.hovered) restart(); else root.resumeNow()
    }
    // Where the line being sung lies from what shows: -1 above, 1 below, 0 in view.
    readonly property int away: {
        const line = current >= 0 ? repeater.itemAt(current) : null;
        if (!line) return 0;
        const middle = line.y + line.height / 2;
        return middle < view.contentY ? -1 : middle > view.contentY + view.height ? 1 : 0;
    }

    HoverHandler { id: reading }
    // Calm Ma placeholder when lyrics are loading, instrumental, or unavailable.
    Column {
        anchors.centerIn: parent
        width: Math.max(0, parent.width - 24)
        spacing: 10
        visible: !root.shown
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 7
            visible: root.loading
            Repeater {
                model: 3
                delegate: Rectangle {
                    id: loadDot
                    required property int index
                    width: 6; height: 6; radius: 3
                    color: Theme.palette.muted
                    SequentialAnimation on opacity {
                        running: root.visible && !root.shown && root.loading
                        loops: Animation.Infinite
                        PauseAnimation { duration: loadDot.index * 160 }
                        NumberAnimation { from: .25; to: .85; duration: 520; easing.type: Easing.InOutSine }
                        NumberAnimation { to: .25; duration: 520; easing.type: Easing.InOutSine }
                        PauseAnimation { duration: (2 - loadDot.index) * 160 }
                    }
                }
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            visible: !root.loading
            textFormat: Text.PlainText
            text: root.instrumental ? "Instrumental" : "No lyrics available"
            font.family: Theme.serifFont
            font.italic: true
            font.pixelSize: 15
            color: Theme.palette.muted
            opacity: .68
        }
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
            // The lines are laid out after they arrive (and again at a new width/height): place the view then.
            onContentHeightChanged: if (root.following) root.follow(true)
            onHeightChanged: if (root.following) root.follow(true)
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
                        Text {
                            id: words
                            visible: !line.isBreak
                            x: 8; y: 5; width: parent.width - 16
                            textFormat: Text.PlainText
                            text: line.modelData.text
                            font.family: Theme.serifFont
                            font.pixelSize: 17
                            font.weight: line.now ? Font.Medium : Font.Normal
                            font.letterSpacing: .1
                            lineHeight: 1.28
                            wrapMode: Text.Wrap
                            color: line.now ? Theme.palette.bright : Theme.palette.text
                            opacity: !root.synced ? .85 : line.now ? 1.0 : line.sung ? .38 : .52
                            transformOrigin: Item.Left
                            scale: !root.synced || line.now ? 1.0 : .95
                            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionPopup } }
                            Behavior on opacity { NumberAnimation { duration: 280; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveGlass } }
                            Behavior on scale { NumberAnimation { duration: 320; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveGlass } }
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
    // Once the lyrics are scrolled so the line being sung is out of view, that line waits at the
    // edge it went past, in the sheet's tone, still turning with the song; a click on it leads back.
    AbstractButton {
        id: pinned
        readonly property bool wanted: root.shown && root.synced && !root.following && root.away !== 0
        readonly property var line: root.current >= 0 ? root.lines[root.current] : null
        anchors.horizontalCenter: parent.horizontalCenter
        y: root.away < 0 ? 4 : parent.height - height - 4
        width: Math.min(parent.width - 24, pinnedWords.implicitWidth + 24); height: 28
        enabled: wanted
        opacity: wanted ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveGlass } }
        Spring { id: lift; value: 1; target: 1; epsilon: .0005 }
        scale: lift.value
        onPressedChanged: lift.to(pressed ? .975 : 1, Theme.springs.press)
        hoverEnabled: true
        focusPolicy: Qt.TabFocus
        Accessible.name: pinnedWords.text
        onClicked: root.resumeNow()
        background: Rectangle {
            radius: height / 2
            color: Theme.mix(Theme.palette.card, Theme.toneFor(pinned), pinned.hovered ? .24 : .16)
            border.width: pinned.visualFocus ? Theme.focusWidth : 0; border.color: Theme.palette.focus
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
        }
        contentItem: Text {
            id: pinnedWords
            textFormat: Text.PlainText
            text: pinned.line && pinned.line.text.length ? pinned.line.text : "• • •"
            font.family: Theme.serifFont
            font.pixelSize: 13
            font.weight: Font.Medium
            color: Theme.toneFor(pinned)
            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight
            leftPadding: 12; rightPadding: 12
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
