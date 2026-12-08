pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Widgets

// A recessed ceramic segmented pill track: a raised ceramic pill glides along Theme.springs.glide
// to the selected segment and its icon shifts to duotone. Supports icon-only segments (`slot` px)
// or icon + compact inline label (`entry.label`) so controls read directly without hover Hints.
// model: [{key, symbol, label, hint, enabled}].
Item {
    id: root
    property var model: []
    property string current: ""
    property color accent: Theme.palette.primary
    // The ink of the icons/labels that are not selected.
    property color rest: Theme.palette.muted
    property bool interactive: true
    property int slot: 40
    signal chosen(string key)
    readonly property int index: model.findIndex(m => m.key === current)
    readonly property bool hasLabels: model.some(m => !!(m && m.label && m.label.length > 0))
    readonly property real pad: 3
    readonly property real slotWidth: hasLabels ? Math.max(slot, maxLabelWidth + 42) : slot
    property real maxLabelWidth: 0
    function recomputeLabels(): void {
        let best = 0;
        for (let i = 0; i < measurer.count; i++) {
            const it = measurer.itemAt(i);
            if (it) best = Math.max(best, it.implicitWidth);
        }
        maxLabelWidth = Math.ceil(best);
    }
    implicitWidth: Math.max(0, model.length) * slotWidth + pad * 2
    implicitHeight: 36

    Repeater {
        id: measurer
        model: root.model.length
        delegate: UiText {
            required property int index
            visible: false
            role: "supporting"; strong: true
            text: (root.model[index] && root.model[index].label) || ""
            onImplicitWidthChanged: root.recomputeLabels()
            Component.onCompleted: root.recomputeLabels()
        }
    }

    // Recessed ceramic groove well.
    ClippingRectangle {
        anchors.fill: parent
        radius: height / 2
        color: Theme.isLight ? Theme.fade(Theme.palette.text, .09) : Theme.fade(Theme.palette.shadow, .46)
        border.width: 1
        border.color: Theme.fade(Theme.palette.text, Theme.isLight ? .08 : .10)
        Rectangle {
            anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
            height: 4
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.fade(Theme.palette.shadow, Theme.isLight ? .12 : .38) }
                GradientStop { position: 1.0; color: "transparent" }
            }
        }
        Rectangle {
            anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
            height: 1
            color: Theme.fade(Theme.isLight ? "#ffffff" : Theme.palette.bright, Theme.isLight ? .42 : .06)
        }
    }

    Spring { id: pill; epsilon: .002 }
    property bool seeded: false
    onIndexChanged: {
        if (index < 0) return;
        if (seeded) pill.to(index, Theme.springs.glide);
        else pill.jump(index);
    }
    Component.onCompleted: { pill.jump(Math.max(0, index)); seeded = true; }

    // Raised tactile ceramic active pill.
    Item {
        visible: root.index >= 0
        x: root.pad + pill.value * root.slotWidth
        y: root.pad
        width: root.slotWidth; height: root.height - root.pad * 2
        Rectangle {
            x: 0; y: 1.5; width: parent.width; height: parent.height
            radius: height / 2
            color: Theme.fade(Theme.palette.shadow, Theme.isLight ? .10 : .32)
        }
        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: Theme.isLight ? Theme.fade(Theme.palette.surface, .94) : Theme.palette.cardRaised
            border.width: 1
            border.color: Theme.fade(root.accent, Theme.isLight ? .28 : .34)
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionPopup } }
            Behavior on border.color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionPopup } }
            Rectangle {
                anchors.fill: parent; radius: height / 2
                color: Theme.fade(root.accent, Theme.isLight ? .08 : .14)
                Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionPopup } }
            }
        }
    }

    Row {
        x: root.pad; y: root.pad
        Repeater {
            model: root.model.length
            delegate: Item {
                id: segment
                required property int index
                readonly property var entry: root.model[index] || ({})
                readonly property bool selected: index === root.index
                readonly property bool usable: entry.enabled !== false
                readonly property string labelText: entry.label || ""
                width: root.slotWidth; height: root.height - root.pad * 2
                opacity: usable ? 1 : Theme.disabledOpacity
                Accessible.role: Accessible.RadioButton
                Accessible.name: labelText.length ? labelText : (entry.hint || entry.key || "")
                Accessible.checked: selected
                Rectangle {
                    anchors.fill: parent; radius: height / 2
                    color: Theme.fade(Theme.palette.text, mouse.containsMouse && !segment.selected && segment.usable ? Theme.hoverAlpha : 0)
                    Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
                }
                Row {
                    anchors.centerIn: parent
                    spacing: segment.labelText.length > 0 ? 6 : 0
                    SymbolIcon {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 16; height: 16
                        name: segment.entry.symbol || ""; filled: segment.selected
                        ink: segment.selected ? root.accent : root.rest
                    }
                    UiText {
                        visible: segment.labelText.length > 0
                        anchors.verticalCenter: parent.verticalCenter
                        text: segment.labelText
                        role: "supporting"; strong: segment.selected
                        color: segment.selected ? Theme.palette.bright : root.rest
                    }
                }
                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    enabled: root.interactive && segment.usable
                    hoverEnabled: root.interactive
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.chosen(segment.entry.key)
                }
            }
        }
    }
}
