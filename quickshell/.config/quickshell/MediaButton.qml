pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects

// Living Centrepiece media ribbon (DESIGN.md §6.1): expands adaptively along Theme.springs.glide
// while media plays, weaving a 6-band live cava silk ribbon (in ArtTone) with the active synced
// lyric line (gliding at a speed synced to the line's remaining duration) or track title.
ControlButton {
    id: root
    property string title: Media.barTitle
    // The last title stays on screen while the ribbon folds away.
    property string shownTitle: ""
    property string playerKey: Media.barPlayer ? Media.barPlayer.dbusName : ""
    property bool playing: Media.playing
    property real offset: 0
    property real maxTextWidth: 360

    // Synced lyrics for the bar player (Lyrics.qml); falls back cleanly to track title.
    readonly property var lyricsResult: Lyrics.resultFor(Media.barPlayer)
    readonly property bool hasSyncedLyrics: !!lyricsResult && lyricsResult.kind === "synced" && !!lyricsResult.lines && lyricsResult.lines.length > 0
    property string activeLyric: ""
    property int activeLineIndex: -1
    property int lineRemainingMs: 4400
    readonly property bool showingSyncedLyric: playing && hasSyncedLyrics && activeLyric.length > 0
    readonly property string displayPhrase: showingSyncedLyric ? activeLyric : shownTitle

    function updateLyric(): void {
        const res = lyricsResult;
        if (!res || res.kind !== "synced" || !res.lines || !res.lines.length || !Media.barPlayer || !Media.barPlayer.positionSupported) {
            activeLineIndex = -1;
            activeLyric = "";
            lineRemainingMs = 4400;
            return;
        }
        const lines = res.lines;
        const pos = Media.barPlayer.position + 0.2;
        let found = -1;
        for (let i = 0; i < lines.length; ++i) {
            if (lines[i].t > pos) break;
            found = i;
        }
        const text = found >= 0 && lines[found] && lines[found].text ? String(lines[found].text).trim() : "";
        if (found !== activeLineIndex) {
            let remainingSec = 4.4;
            if (found >= 0 && found + 1 < lines.length && lines[found + 1] && lines[found + 1].t > pos)
                remainingSec = lines[found + 1].t - pos;
            lineRemainingMs = Math.max(1200, Math.round(remainingSec * 1000));
            activeLineIndex = found;
        }
        activeLyric = text;
    }

    onLyricsResultChanged: {
        activeLineIndex = -1;
        updateLyric();
    }
    onPlayingChanged: {
        updateLyric();
        syncSpectrumAsk();
    }
    onVisibleChanged: syncSpectrumAsk()

    Timer {
        interval: 250
        repeat: true
        running: root.playing && root.hasSyncedLyrics && root.visible
        onTriggered: root.updateLyric()
    }

    // Register with AudioSpectrum only while visible and playing so cava stays idle when quiet.
    property bool askingSpectrum: false
    function syncSpectrumAsk(): void {
        const want = root.visible && root.playing;
        if (want === askingSpectrum) return;
        askingSpectrum = want;
        AudioSpectrum.askers = Math.max(0, AudioSpectrum.askers + (want ? 1 : -1));
    }
    Component.onDestruction: {
        if (askingSpectrum) {
            askingSpectrum = false;
            AudioSpectrum.askers = Math.max(0, AudioSpectrum.askers - 1);
        }
    }

    leftPadding: 9
    rightPadding: 11
    implicitHeight: 30
    round: true
    compact: true
    accent: Media.tone
    ink: root.selected ? Theme.palette.bright : Theme.palette.text

    readonly property real textWidth: Math.min(root.maxTextWidth, label.implicitWidth)
    readonly property real fullWidth: Math.ceil(Math.max(84, textWidth + silkWave.width + 9 + leftPadding + rightPadding))
    readonly property real wanted: playing ? fullWidth : 0

    Spring { id: size; epsilon: .3 }
    property bool seeded: false
    Component.onCompleted: {
        size.jump(wanted);
        seeded = true;
        if (title.length) shownTitle = title;
        updateLyric();
        syncSpectrumAsk();
    }
    onWantedChanged: if (seeded) size.to(wanted, Theme.springs.glide); else size.jump(wanted)

    readonly property real overflow: Math.max(0, label.implicitWidth - viewport.width)
    readonly property bool scrolling: playing && overflow > 2

    visible: size.value > .5
    opacity: Math.max(0, Math.min(1, size.value / 56))
    implicitWidth: Math.round(size.value)
    Layout.preferredWidth: implicitWidth

    allowHint: true
    hint: shownTitle + (Media.barPlayer && Media.barPlayer.trackArtist ? "\n" + Media.clean(Media.barPlayer.trackArtist) : "")
    Accessible.name: "Media · " + shownTitle

    onTitleChanged: {
        if (title.length) shownTitle = title;
        activeLineIndex = -1;
        activeLyric = "";
        updateLyric();
        restartScroll();
    }
    onDisplayPhraseChanged: restartScroll()
    onPlayerKeyChanged: {
        activeLineIndex = -1;
        activeLyric = "";
        updateLyric();
        restartScroll();
    }
    onOverflowChanged: restartScroll()

    function restartScroll(): void {
        lyricGlide.stop();
        titleScroll.stop();
        offset = 0;
        if (!scrolling) return;
        if (showingSyncedLyric) lyricGlide.start();
        else titleScroll.start();
    }
    onScrollingChanged: restartScroll()

    // Duration-synced lyric glide: starts after 350 ms and finishes before the next lyric line.
    SequentialAnimation {
        id: lyricGlide
        paused: root.hovered && running
        PauseAnimation { duration: 350 }
        NumberAnimation {
            target: root
            property: "offset"
            from: 0
            to: root.overflow
            duration: Math.max(1200, root.lineRemainingMs - 850)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.35, 0, 0.25, 1, 1, 1]
        }
    }

    // Gentle looping glide when displaying a long track title without synced lyrics.
    SequentialAnimation {
        id: titleScroll
        loops: Animation.Infinite
        paused: root.hovered && running
        PauseAnimation { duration: 350 }
        NumberAnimation {
            target: root
            property: "offset"
            from: 0
            to: root.overflow
            duration: Math.max(1200, root.overflow / 36 * 1000)
            easing.type: Easing.BezierSpline
            easing.bezierCurve: [0.35, 0, 0.25, 1, 1, 1]
        }
        PauseAnimation { duration: 1200 }
        NumberAnimation {
            target: root
            property: "offset"
            to: 0
            duration: Math.max(1000, root.overflow / 44 * 1000)
            easing.type: Easing.InOutSine
        }
        PauseAnimation { duration: 900 }
    }

    contentItem: Item {
        clip: true
        Row {
            anchors.verticalCenter: parent.verticalCenter
            x: Math.max(0, (parent.width - width) / 2)
            spacing: 9

            // 6-band live cava silk ribbon in ArtTone: 2 cubic-spline threads driven directly
            // by all 6 frequency bands with snappy beat attack (0.48) and silky decay (0.14).
            Canvas {
                id: silkWave
                anchors.verticalCenter: parent.verticalCenter
                width: 42
                height: 16
                renderStrategy: Canvas.Cooperative

                property real phase: 0
                property var bands: [0.2, 0.25, 0.3, 0.25, 0.2, 0.15]

                Timer {
                    interval: 25
                    repeat: true
                    running: root.visible && root.playing
                    onTriggered: {
                        silkWave.phase += 0.068;
                        const live = AudioSpectrum.available && AudioSpectrum.levels && AudioSpectrum.levels.length > 0;
                        const lv = live ? AudioSpectrum.levels : null;
                        const cur = silkWave.bands;
                        for (let i = 0; i < 6; ++i) {
                            let target;
                            if (live) {
                                const raw = Math.max(0, Math.min(1, Number(lv[i] || 0)));
                                // Keep a subtle living breath floor during quiet pauses while
                                // letting real bass/mid/treble peaks drive the full dynamic range.
                                target = raw > 0.01
                                    ? Math.min(1.0, 0.12 + raw * 0.88)
                                    : 0.08 + 0.05 * Math.abs(Math.sin(silkWave.phase * 1.4 + i * 0.9));
                            } else {
                                target = 0.18 + 0.34 * Math.abs(Math.sin(silkWave.phase * 1.9 + i * 0.95));
                            }
                            const k = target > cur[i] ? 0.48 : 0.14;
                            cur[i] += (target - cur[i]) * k;
                        }
                        silkWave.requestPaint();
                    }
                }

                Connections {
                    target: root
                    function onAccentChanged(): void { silkWave.requestPaint(); }
                }

                function rgba(c: color, a: real): string {
                    return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + "," + a + ")";
                }

                function drawThread(ctx: var, signFlip: real, phaseShift: real, scale: real, alpha: real, lw: real): void {
                    const w = width, h = height, mid = h / 2;
                    const pts = [{ x: 2, y: mid }];
                    for (let i = 0; i < 6; ++i) {
                        const u = (i + 1) / 7;
                        const px = 2 + u * (w - 4);
                        const env = Math.sin(Math.PI * u);
                        const dir = (i % 2 === 0 ? 1 : -1) * signFlip;
                        const wave = Math.sin(silkWave.phase * 3.2 + i * 1.15 + phaseShift) * 0.26 + 0.74 * dir;
                        const amp = (h * 0.44) * silkWave.bands[i] * scale * (0.55 + 0.45 * env);
                        pts.push({ x: px, y: mid + wave * amp });
                    }
                    pts.push({ x: w - 2, y: mid });

                    ctx.beginPath();
                    ctx.moveTo(pts[0].x, pts[0].y);
                    for (let i = 0; i < pts.length - 1; ++i) {
                        const p0 = pts[Math.max(0, i - 1)];
                        const p1 = pts[i];
                        const p2 = pts[i + 1];
                        const p3 = pts[Math.min(pts.length - 1, i + 2)];
                        ctx.bezierCurveTo(
                            p1.x + (p2.x - p0.x) / 6, p1.y + (p2.y - p0.y) / 6,
                            p2.x - (p3.x - p1.x) / 6, p2.y - (p3.y - p1.y) / 6,
                            p2.x, p2.y
                        );
                    }
                    ctx.strokeStyle = rgba(root.accent, alpha);
                    ctx.lineWidth = lw;
                    ctx.lineCap = "round";
                    ctx.lineJoin = "round";
                    ctx.stroke();
                }

                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    // Counter-phase echo silk thread behind primary ArtTone thread.
                    drawThread(ctx, -1, 1.3, 0.76, 0.34, 1.3);
                    drawThread(ctx, 1, 0, 1.0, 0.96, 1.75);
                }
            }

            Item {
                id: viewport
                anchors.verticalCenter: parent.verticalCenter
                width: root.textWidth
                height: 20
                clip: true
                // Soft edges where the phrase is clipped.
                layer.enabled: root.overflow > 2
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: fadeMask
                    maskThresholdMin: .5
                    maskSpreadAtMin: 1
                }
                UiText {
                    id: label
                    x: -root.offset
                    anchors.verticalCenter: parent.verticalCenter
                    text: root.displayPhrase
                    role: "body"
                    color: root.ink
                }
            }
        }

        Rectangle {
            id: fadeMask
            width: viewport.width
            height: viewport.height
            visible: false
            layer.enabled: true
            readonly property real edge: Math.min(.18, 16 / Math.max(1, width))
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.rgba(0, 0, 0, root.offset > 1 ? 0 : 1) }
                GradientStop { position: fadeMask.edge; color: "black" }
                GradientStop { position: 1 - fadeMask.edge; color: "black" }
                GradientStop { position: 1; color: Qt.rgba(0, 0, 0, root.offset < root.overflow - 1 ? 0 : 1) }
            }
        }
    }
}
