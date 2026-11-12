pragma ComponentBehavior: Bound
import QtQuick

// A row of mutually exclusive segments; a tinted pill slides to the selected one.
// model: [{key, label, enabled}] · current: the selected key ("" = none).
FocusScope {
    id: root
    property var model: []
    property string current: ""
    property bool busy: false
    signal chosen(string key)
    readonly property int index: model.findIndex(m => m.key === current)
    implicitHeight: 34
    activeFocusOnTab: true
    Keys.onPressed: event => {
        if (event.key !== Qt.Key_Left && event.key !== Qt.Key_Right) return;
        const step = event.key === Qt.Key_Left ? -1 : 1;
        for (let i = (index < 0 ? 0 : index) + step; i >= 0 && i < model.length; i += step) {
            if (model[i].enabled !== false) { chosen(model[i].key); break; }
        }
        event.accepted = true;
    }
    Rectangle {
        anchors.fill: parent
        radius: Theme.controlRadius + 2
        color: Theme.palette.card
        border.width: root.activeFocus ? 1 : 0
        border.color: Theme.palette.focus
    }
    Rectangle {
        id: pill
        readonly property real slot: (root.width - 6) / Math.max(1, root.model.length)
        visible: root.index >= 0
        x: 3 + slot * Math.max(0, root.index); y: 3
        width: slot; height: root.height - 6
        radius: Theme.controlRadius
        color: Theme.fade(Theme.toneFor(root), Theme.selectedAlpha)
        Behavior on x { NumberAnimation { duration: 300; easing.type: Easing.OutQuint } }
    }
    Row {
        x: 3; y: 3
        // Keyed by count, so a new model array (same segments, new flags) updates the
        // segments in place instead of rebuilding them.
        Repeater {
            model: root.model.length
            delegate: Item {
                id: segment
                required property int index
                readonly property var modelData: root.model[index] || ({})
                readonly property bool selected: index === root.index
                readonly property bool usable: modelData.enabled !== false
                width: pill.slot; height: root.height - 6
                opacity: usable ? 1 : Theme.disabledOpacity
                Rectangle {
                    anchors.fill: parent; radius: Theme.controlRadius
                    color: Theme.fade(Theme.palette.text, mouse.containsMouse && !segment.selected && segment.usable ? Theme.hoverAlpha : 0)
                }
                UiText {
                    anchors.centerIn: parent
                    text: segment.modelData.label; role: "body"; strong: segment.selected
                    color: segment.selected ? Theme.palette.bright : Theme.palette.text
                }
                MouseArea {
                    id: mouse
                    anchors.fill: parent; hoverEnabled: true
                    enabled: segment.usable
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.chosen(segment.modelData.key)
                }
            }
        }
    }
}
