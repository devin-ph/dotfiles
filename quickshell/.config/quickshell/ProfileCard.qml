pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Widgets

// Full-width 3-step recessed ceramic performance profile strip (Quiet · Balanced · Perf).
// Each segment renders its Phosphor light/duotone icon + concise inline label (zero hover Hints);
// the active segment glides as a raised tactile ceramic pill along Theme.springs.glide. Any
// firmware thermal/lap throttling displays cleanly inline as a compact warning pill.
FocusScope {
    id: root
    property color tone: Theme.palette.primary
    // The sheet's key scope: Escape and Tab reach the sheet from any control in here.
    property Item keyScope: null
    Keys.forwardTo: keyScope ? [keyScope] : []

    readonly property int index: Performance.profiles.findIndex(p => p.key === Performance.selected)
    readonly property var current: index >= 0 ? Performance.profiles[index] : null
    function shortLabel(key: string, fallback: string): string {
        return key === "power-saver" ? "Quiet"
            : key === "balanced" ? "Balanced"
            : key === "performance" ? "Performance" : fallback;
    }

    implicitHeight: segments.height + (degradedPill.visible ? 6 + degradedPill.height : 0)
    activeFocusOnTab: true
    Accessible.role: Accessible.RadioButton
    Accessible.name: "Performance profile · " + (current ? current.label : "")
    function step(delta: int): void {
        for (let i = Math.max(0, index) + delta; i >= 0 && i < Performance.profiles.length; i += delta)
            if (Performance.supported(Performance.profiles[i].key)) { Performance.setProfile(Performance.profiles[i].key); return; }
    }
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Left) step(-1);
        else if (event.key === Qt.Key_Right) step(1);
        else { event.accepted = false; return; }
        event.accepted = true;
    }

    Item {
        id: segments
        width: parent.width
        height: 40
        readonly property real pad: 4
        readonly property real slot: (width - pad * 2) / Math.max(1, Performance.profiles.length)

        // Recessed ceramic well.
        ClippingRectangle {
            anchors.fill: parent
            radius: Theme.cardRadius
            color: Theme.isLight ? Theme.fade(Theme.palette.text, .09) : Theme.fade(Theme.palette.shadow, .46)
            border.width: root.activeFocus && root.focusReason !== Qt.MouseFocusReason ? Theme.focusWidth : 1
            border.color: root.activeFocus && root.focusReason !== Qt.MouseFocusReason
                ? Theme.palette.focus : Theme.fade(Theme.palette.text, Theme.isLight ? .08 : .10)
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
                color: Theme.fade(Theme.isLight ? "#ffffff" : Theme.palette.bright, Theme.isLight ? .44 : .06)
            }
        }

        Spring { id: pill; epsilon: .002 }
        property bool seeded: false
        Connections {
            target: root
            function onIndexChanged(): void {
                if (segments.seeded) pill.to(Math.max(0, root.index), Theme.springs.glide);
                else pill.jump(Math.max(0, root.index));
            }
        }
        Component.onCompleted: { pill.jump(Math.max(0, root.index)); seeded = true; }

        // Raised tactile ceramic active pill gliding on Theme.springs.glide.
        Item {
            visible: root.index >= 0
            x: segments.pad + pill.value * segments.slot
            y: segments.pad
            width: segments.slot; height: segments.height - segments.pad * 2
            Rectangle {
                x: 0; y: 1.5; width: parent.width; height: parent.height
                radius: Theme.controlRadius - 1
                color: Theme.fade(Theme.palette.shadow, Theme.isLight ? .10 : .32)
            }
            Rectangle {
                anchors.fill: parent
                radius: Theme.controlRadius - 1
                color: Theme.isLight ? Theme.fade(Theme.palette.surface, .95) : Theme.palette.cardRaised
                border.width: 1
                border.color: Theme.fade(Theme.palette.text, Theme.isLight ? .08 : .10)
                Rectangle {
                    anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                    anchors.margins: 1
                    height: 1
                    color: Theme.fade(Theme.isLight ? "#ffffff" : Theme.palette.bright, Theme.isLight ? .72 : .08)
                }
            }
        }

        Row {
            x: segments.pad; y: segments.pad
            Repeater {
                model: Performance.profiles
                delegate: Item {
                    id: segment
                    required property var modelData
                    required property int index
                    readonly property bool selected: index === root.index
                    readonly property bool usable: Performance.supported(modelData.key)
                    width: segments.slot; height: segments.height - segments.pad * 2
                    opacity: usable ? 1 : Theme.disabledOpacity
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: modelData.label
                    Accessible.checked: selected
                    Rectangle {
                        anchors.fill: parent; radius: Theme.controlRadius - 1
                        color: Theme.fade(Theme.palette.text, mouse.containsMouse && !segment.selected && segment.usable ? Theme.hoverAlpha : 0)
                        Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
                    }
                    Row {
                        anchors.centerIn: parent
                        spacing: 6
                        SymbolIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 15; height: 15
                            name: segment.modelData.symbol
                            filled: segment.selected
                            ink: segment.selected ? root.tone : Theme.palette.muted
                        }
                        UiText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.shortLabel(segment.modelData.key, segment.modelData.label)
                            role: "supporting"; strong: segment.selected
                            color: segment.selected ? Theme.palette.bright : Theme.palette.muted
                        }
                    }
                    MouseArea {
                        id: mouse
                        anchors.fill: parent; hoverEnabled: true
                        enabled: segment.usable
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Performance.setProfile(segment.modelData.key)
                    }
                }
            }
        }
    }

    // Inline degradation pill when firmware limits performance (zero hover Hints).
    Rectangle {
        id: degradedPill
        visible: Performance.degraded.length > 0
        y: segments.height + 6
        width: parent.width
        height: 24
        radius: 12
        color: Theme.fade(Theme.palette.warning, Theme.isLight ? .14 : .18)
        Row {
            anchors.left: parent.left; anchors.leftMargin: 10
            anchors.right: parent.right; anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            SymbolIcon {
                anchors.verticalCenter: parent.verticalCenter
                width: 13; height: 13
                name: "dialog-warning"
                ink: Theme.palette.warning
            }
            UiText {
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(0, parent.width - 19)
                text: Performance.degraded
                role: "caption"; strong: true
                color: Theme.palette.warning
                elide: Text.ElideRight
            }
        }
    }
}
