import QtQuick
import QtQuick.Effects

// The shared tactile Washi & Shoji paper surface (DESIGN.md §3.1–3.2).
// Two canonical materials:
//   - "washi": high-opacity matte kozo paper (sheets, launcher, polkit, key guide, cards)
//     with the Double-Paper Optical Rim (subtle top-corner natural-light wash + 1 px inner warm
//     paper sheen + feathered hue-tinted ambient shadow) and procedural kozo paper grain.
//   - "veil": softly translucent shoji screen (top bar, hints, OSD, toasts, picker ribbon)
//     with subtle tinted edge and fine procedural paper grain.
// Legacy material names ("sheet", "control" -> washi; "island", "osd", "hint" -> veil) remain
// supported for pre-Layer-5/6 callers.
Item {
    id: root
    property string material: "veil"
    // A feathered hue-tinted drop shadow; the enclosing window must leave room for it.
    property bool shadow: false
    // Fine procedural kozo paper grain shader (respects Theme.grainOpacity).
    property bool grain: true
    // Double-Paper Optical Rim on Washi surfaces (diffused top light wash + soft 1 px inner sheen).
    property bool opticalRim: isWashi

    readonly property bool isWashi: material === "washi" || material === "sheet" || material === "control"
    readonly property bool isVeil: !isWashi
    // Compatibility property for callers checking elevation state.
    readonly property bool raised: isWashi || material === "osd"

    property alias color: fill.color
    property alias radius: fill.radius
    property alias border: fill.border
    default property alias content: fill.data

    RectangularShadow {
        anchors.fill: fill
        visible: root.shadow
        radius: fill.radius
        offset.y: 4
        blur: Theme.isLight ? 24 : 22
        spread: -2
        color: Theme.palette.shadow
    }

    Rectangle {
        id: fill
        anchors.fill: parent
        radius: root.material === "washi" || root.material === "sheet" || root.material === "osd"
            ? Theme.sheetRadius
            : root.material === "island" ? Theme.islandRadius : Theme.controlRadius
        color: root.isWashi ? Theme.palette.washi : Theme.palette.veil
        border.width: 1
        border.color: Theme.palette.edge

        // Double-Paper Optical Rim — part 1: whisper-subtle diffused natural-light wash from top.
        Rectangle {
            visible: root.opticalRim
            anchors.fill: parent
            anchors.margins: 1
            radius: Math.max(0, fill.radius - 1)
            gradient: Gradient {
                orientation: Gradient.Vertical
                GradientStop { position: 0.0; color: Qt.rgba(1.0, 0.992, 0.965, Theme.isLight ? 0.14 : 0.045) }
                GradientStop { position: 0.36; color: Qt.rgba(1.0, 0.992, 0.965, 0.0) }
            }
        }

        // Double-Paper Optical Rim — part 2: ultra-soft 1 px inner warm paper sheen.
        Rectangle {
            visible: root.opticalRim
            anchors.fill: parent
            anchors.margins: 1
            radius: Math.max(0, fill.radius - 1)
            color: "transparent"
            border.width: 1
            border.color: Theme.isLight ? Qt.rgba(1.0, 0.996, 0.98, 0.35) : Qt.rgba(1.0, 0.99, 0.96, 0.06)
        }

        // Subtle procedural Washi kozo-fibre grain, SDF-clipped cleanly to the rounded surface.
        ShaderEffect {
            anchors.fill: parent
            visible: root.grain && Theme.grainOpacity > 0 && width > 0 && height > 0
            readonly property vector2d uSize: Qt.vector2d(width, height)
            readonly property real uGrainOpacity: Theme.grainOpacity
            readonly property real uIsLight: Theme.isLight ? 1.0 : 0.0
            readonly property real uRadius: fill.radius
            fragmentShader: Qt.resolvedUrl("shaders/washi_grain.frag.qsb")
        }
    }
}
