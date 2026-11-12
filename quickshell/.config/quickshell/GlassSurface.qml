import QtQuick
import QtQuick.Effects

// The shared glass surface (ticket 12, built from the bar's island surface). Every UI-host
// surface is drawn with it: bar islands, sheets (popups and the audio mixer), hints and the
// OSD. Its fill, edge and highlight come from the animated Theme, so all of them fade together
// on a wallpaper change. The compositor blurs what is behind it: each UI-host layer namespace
// has a blur layer rule in ~/.config/hypr/rules.lua (popups are blurred with their bar). The
// fill is translucent enough for that blur to read as frosted glass.
Item {
    id: root
    // island: bar islands · sheet: popups and the mixer · osd: the on-screen display ·
    // hint, control: small surfaces.
    property string material: "island"
    // A soft drop shadow in the palette's shadow colour; the window must leave room for it.
    property bool shadow: false
    property alias color: fill.color
    property alias radius: fill.radius
    property alias border: fill.border
    readonly property bool raised: material === "island" || material === "osd" || material === "sheet"
    default property alias content: fill.data
    RectangularShadow {
        anchors.fill: fill
        visible: root.shadow
        radius: fill.radius
        offset.y: 6
        blur: 22
        spread: -4
        color: Theme.palette.shadow
    }
    Rectangle {
        id: fill
        anchors.fill: parent
        radius: root.material === "island" ? Theme.islandRadius
            : root.material === "sheet" || root.material === "osd" ? Theme.sheetRadius : Theme.controlRadius
        color: root.material === "island" ? Theme.palette.bar : Theme.palette.popup
        border.width: 1
        border.color: Theme.palette.edge
        // A hairline highlight along the top edge.
        Rectangle {
            visible: root.raised
            x: fill.radius; y: 1
            width: parent.width - fill.radius * 2; height: 1
            color: Theme.fade(Theme.palette.bright, .09)
        }
    }
}
