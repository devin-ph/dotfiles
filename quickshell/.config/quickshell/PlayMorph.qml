import QtQuick
import QtQuick.Shapes

// The play/pause glyph of the media deck's play button: two shapes that morph between the two
// pause bars and the two halves of the play triangle on a spring, instead of swapping icons.
Item {
    id: root
    property bool playing: false
    property color ink: Theme.palette.onAccent
    implicitWidth: 20; implicitHeight: 20
    // 0 = pause (it plays), 1 = play; the points move linearly between the two shapes.
    Spring { id: morph; epsilon: .002 }
    property bool started: false
    onPlayingChanged: { if (started) morph.to(playing ? 0 : 1, Theme.springs.morph); else morph.jump(playing ? 0 : 1); }
    Component.onCompleted: { morph.jump(playing ? 0 : 1); started = true; }
    readonly property var pause: [[[6.5, 5], [10, 5], [10, 19], [6.5, 19]], [[14, 5], [17.5, 5], [17.5, 19], [14, 19]]]
    readonly property var play: [[[7.5, 4.6], [13.6, 8.3], [13.6, 15.7], [7.5, 19.4]], [[13.6, 8.3], [19.6, 12], [19.6, 12], [13.6, 15.7]]]
    function points(half: int): var {
        const t = morph.value, s = width / 24;
        const out = root.pause[half].map((p, i) => Qt.point((p[0] + (root.play[half][i][0] - p[0]) * t) * s, (p[1] + (root.play[half][i][1] - p[1]) * t) * s));
        return out.concat([out[0]]);
    }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: root.ink; strokeColor: root.ink
            strokeWidth: 1.6 * root.width / 24; joinStyle: ShapePath.RoundJoin
            PathPolyline { path: root.points(0) }
        }
        ShapePath {
            fillColor: root.ink; strokeColor: root.ink
            strokeWidth: 1.6 * root.width / 24; joinStyle: ShapePath.RoundJoin
            PathPolyline { path: root.points(1) }
        }
    }
}
