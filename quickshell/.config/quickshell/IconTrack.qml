pragma ComponentBehavior: Bound
import QtQuick

// A capsule of icon segments, one of them selected: a tinted pill slides to it and its icon fills.
// The capture overlay's capture or record and region or window choices, and the OSD's performance
// profile (read-only there). model: [{key, symbol, hint, enabled}]; hints show on hover.
Item {
    id: root
    property var model: []
    property string current: ""
    property color accent: Theme.palette.primary
    // The ink of the icons that are not selected.
    property color rest: Theme.palette.text
    property bool interactive: true
    property int slot: 40
    signal chosen(string key)
    readonly property int index: model.findIndex(m => m.key === current)
    implicitWidth: model.length * slot + 6
    implicitHeight: 36
    Rectangle { anchors.fill: parent; radius: height / 2; color: Theme.fade(Theme.palette.text, .07) }
    Rectangle {
        visible: root.index >= 0
        x: 3 + root.slot * Math.max(0, root.index); y: 3
        width: root.slot; height: root.height - 6; radius: height / 2
        color: Theme.fade(root.accent, Theme.selectedAlpha)
        border.width: 1; border.color: Theme.fade(root.accent, .35)
        Behavior on x { NumberAnimation { duration: 320; easing.type: Easing.OutQuint } }
        Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionPopup } }
    }
    Row {
        x: 3; y: 3
        Repeater {
            model: root.model.length
            delegate: Item {
                id: segment
                required property int index
                readonly property var entry: root.model[index] || ({})
                readonly property bool selected: index === root.index
                readonly property bool usable: entry.enabled !== false
                width: root.slot; height: root.height - 6
                opacity: usable ? 1 : Theme.disabledOpacity
                Rectangle {
                    anchors.fill: parent; radius: height / 2
                    color: Theme.fade(Theme.palette.text, mouse.containsMouse && !segment.selected && segment.usable ? Theme.hoverAlpha : 0)
                }
                SymbolIcon {
                    anchors.centerIn: parent
                    width: 18; height: 18
                    name: segment.entry.symbol || ""; filled: segment.selected
                    ink: segment.selected ? root.accent : root.rest
                }
                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    enabled: root.interactive && segment.usable
                    hoverEnabled: root.interactive
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.chosen(segment.entry.key)
                }
                Hint { owner: segment; requested: mouse.containsMouse; text: segment.entry.hint || "" }
            }
        }
    }
}
