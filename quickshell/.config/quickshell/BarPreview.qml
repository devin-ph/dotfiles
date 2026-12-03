pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import "Palette.js" as Palette

// The bar over the wallpaper picker's backdrop (PickerWindow), as the backdrop's palette would draw
// it: its three islands where the screen's bar lies, the same size, with its metrics, workspaces,
// clock and right-island controls read live, in the colours that wallpaper would give the theme
// (Picker.paletteOf). Until a wallpaper's palette lands the last one stays; the colours then fade
// to it. It takes no input: a click on it closes the picker, as anywhere outside the filmstrip.
// The islands lie on `frost`, the blurred backdrop, which must start at this item's top-left.
Item {
    id: root
    required property ShellScreen screen
    required property Item frost
    // Off while the picker opens, closes or is hidden: a new palette shows at once.
    property bool animated: false
    height: bar.y + bar.height

    readonly property var target: Picker.paletteOf(Picker.backdrop, Picker.paletteRevision)
    property var from: null
    property var to: null
    property real progress: 1
    // The tones follow the target palette, as the theme's do mid-transition.
    readonly property var plan: to ? Palette.tonePlan(to) : null
    readonly property var c: to ? Palette.presentation(Palette.blend(from, to, progress), plan) : Theme.palette
    onTargetChanged: show()
    Component.onCompleted: show()
    function show(): void {
        if (!target || target === to) return;
        fade.stop();
        if (!to || !animated) { from = target; to = target; progress = 1; return; }
        from = Palette.blend(from, to, progress);
        to = target;
        progress = 0;
        fade.start();
    }
    NumberAnimation { id: fade; target: root; property: "progress"; to: 1; duration: Theme.motionGlow; easing.type: Easing.InOutSine }

    readonly property var monitor: Hyprland.monitorFor(screen)
    readonly property var workspaces: Hyprland.workspaces.values.filter(w => w.monitor === monitor && !w.name.startsWith("special:"))
    SystemClock { id: clock; precision: SystemClock.Seconds }

    // Where the bar window lies (Bar: 8 px from the top, 10 px from the sides).
    Item {
        id: bar
        x: 10; y: 8
        width: parent.width - 20; height: Theme.barHeight

        Item {
            id: leftIsland
            width: Theme.islandPad * 2 + metrics.width + dots.width + 12; height: parent.height
            FrostPatch {
                anchors.fill: parent
                backdrop: root.frost
                radius: Theme.islandRadius
                area: Qt.rect(bar.x + leftIsland.x, bar.y, leftIsland.width, leftIsland.height)
            }
            GlassSurface {
                anchors.fill: parent
                color: root.c.bar
                border.color: root.c.edge
                Row {
                    id: metrics
                    x: Theme.islandPad
                    height: parent.height
                    Repeater {
                        model: ["CPU", "GPU", "MEM", "DSK"]
                        delegate: Item {
                            id: metric
                            required property string modelData
                            readonly property string severity: Metrics.severityFor(modelData)
                            readonly property color hue: root.c[({CPU: "toneCpu", GPU: "toneGpu", MEM: "toneMemory", DSK: "toneDisk"})[modelData]]
                            readonly property color tone: severity === "critical" ? root.c.critical : severity === "warning" ? root.c.warning : root.c.text
                            width: 60; height: parent.height
                            Row {
                                anchors.centerIn: parent
                                spacing: 6
                                SymbolIcon {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: Theme.barIconSize; height: Theme.barIconSize
                                    name: "local/metric-" + ({CPU: "cpu", GPU: "gpu", MEM: "memory", DSK: "disk"})[metric.modelData]
                                    ink: metric.severity === "normal" ? metric.hue : metric.tone
                                }
                                UiText {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: (metric.modelData === "CPU" ? Metrics.cpu : metric.modelData === "GPU" ? Metrics.gpu
                                        : metric.modelData === "MEM" ? Metrics.memory : Metrics.disk) || "n/a"
                                    numeric: true
                                    color: metric.tone
                                }
                            }
                        }
                    }
                }
                Row {
                    id: dots
                    x: Theme.islandPad + metrics.width + 6
                    height: parent.height
                    Repeater {
                        model: root.workspaces
                        delegate: Item {
                            id: slot
                            required property var modelData
                            readonly property int marker: modelData.active ? 24 : 8
                            width: marker + 7; height: parent.height
                            Rectangle {
                                anchors.centerIn: parent
                                width: slot.marker; height: 8; radius: 4
                                color: slot.modelData.urgent ? root.c.critical : slot.modelData.active ? root.c.primary
                                    : Theme.fade(root.c.text, slot.modelData.toplevels.values.length > 0 ? .62 : .22)
                            }
                        }
                    }
                }
            }
        }

        Item {
            id: centreIsland
            anchors.horizontalCenter: parent.horizontalCenter
            width: time.width + 26 + Theme.islandPad * 2; height: parent.height
            readonly property real beat: clock.date.getSeconds() % 2 ? .55 : 1
            FrostPatch {
                anchors.fill: parent
                backdrop: root.frost
                radius: Theme.islandRadius
                area: Qt.rect(bar.x + centreIsland.x, bar.y, centreIsland.width, centreIsland.height)
            }
            GlassSurface {
                anchors.fill: parent
                color: root.c.bar
                border.color: root.c.edge
                Row {
                    id: time
                    anchors.centerIn: parent
                    UiText { text: Qt.formatDateTime(clock.date, "HH"); role: "clock"; color: root.c.bright; anchors.verticalCenter: parent.verticalCenter }
                    UiText {
                        text: ":"; role: "clock"; color: root.c.toneCalendar
                        anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: -1
                        leftPadding: 1; rightPadding: 1
                        opacity: centreIsland.beat
                        Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.InOutSine } }
                    }
                    UiText { text: Qt.formatDateTime(clock.date, "mm"); role: "clock"; color: root.c.bright; anchors.verticalCenter: parent.verticalCenter }
                }
            }
        }

        Item {
            id: rightIsland
            anchors.right: parent.right
            width: controls.width + Theme.islandPad * 2; height: parent.height
            FrostPatch {
                anchors.fill: parent
                backdrop: root.frost
                radius: Theme.islandRadius
                area: Qt.rect(bar.x + rightIsland.x, bar.y, rightIsland.width, rightIsland.height)
            }
            GlassSurface {
                anchors.fill: parent
                color: root.c.bar
                border.color: root.c.edge
                // ControlCluster's controls, each the size of a bar control.
                Row {
                    id: controls
                    anchors.centerIn: parent
                    height: Theme.barHeight
                    RecordingButton { visible: Recorder.recording; hoverEnabled: false; anchors.verticalCenter: parent.verticalCenter }
                    MediaButton { ink: root.c.text; hoverEnabled: false; anchors.verticalCenter: parent.verticalCenter }
                    Item {
                        visible: Fcitx.available
                        width: Theme.barControlHeight; height: Theme.barControlHeight
                        anchors.verticalCenter: parent.verticalCenter
                        UiText { anchors.centerIn: parent; text: Fcitx.code; role: "label"; color: Fcitx.active ? root.c.toneInput : root.c.muted }
                    }
                    Item {
                        visible: Mixer.listening.length > 0
                        width: Theme.barControlHeight; height: Theme.barControlHeight
                        anchors.verticalCenter: parent.verticalCenter
                        readonly property bool off: Mixer.muted(Mixer.defaultSource)
                        SymbolIcon {
                            anchors.centerIn: parent
                            width: Theme.barIconSize; height: Theme.barIconSize
                            name: parent.off ? "local/microphone-slash" : "local/microphone"
                            ink: parent.off ? root.c.muted : root.c.toneAudio
                        }
                    }
                    Item {
                        width: Theme.barControlHeight; height: Theme.barControlHeight
                        anchors.verticalCenter: parent.verticalCenter
                        SymbolIcon {
                            anchors.centerIn: parent
                            width: Theme.barIconSize; height: Theme.barIconSize
                            name: Mixer.outputIcon
                            ink: Mixer.muted(Mixer.defaultSink) ? root.c.muted : root.c.toneAudio
                        }
                    }
                    Item {
                        width: Theme.barControlHeight; height: Theme.barControlHeight
                        anchors.verticalCenter: parent.verticalCenter
                        SymbolIcon {
                            anchors.centerIn: parent
                            width: Theme.barIconSize; height: Theme.barIconSize
                            name: Connectivity.icon
                            ink: Connectivity.connected || !Connectivity.wired && Connectivity.wifiBusy ? root.c.toneConnectivity : root.c.muted
                        }
                        Rectangle {
                            visible: Connectivity.portal || Connectivity.limited
                            width: 6; height: 6; radius: 3
                            x: parent.width - 9; y: 5
                            color: root.c.warning
                            border.width: 1; border.color: root.c.bar
                        }
                    }
                    Item {
                        visible: Battery.available
                        width: Theme.barControlHeight; height: Theme.barControlHeight
                        anchors.verticalCenter: parent.verticalCenter
                        BatteryGlyph {
                            anchors.centerIn: parent
                            width: 22; height: 12
                            ink: Battery.severity === "critical" ? root.c.critical : Battery.severity === "warning" ? root.c.warning : root.c.toneBattery
                        }
                    }
                    Item {
                        width: Theme.barControlHeight; height: Theme.barControlHeight
                        anchors.verticalCenter: parent.verticalCenter
                        SymbolIcon {
                            anchors.centerIn: parent
                            width: Theme.barIconSize; height: Theme.barIconSize
                            name: Notifications.dnd ? "status/notifications-disabled" : "legacy/preferences-system-notifications"
                            ink: Notifications.dnd ? root.c.muted : root.c.toneNotifications
                        }
                        Rectangle {
                            visible: Notifications.count > 0 && !Notifications.dnd
                            width: 6; height: 6; radius: 3
                            x: parent.width - 12; y: 6
                            color: root.c.highlight
                            border.width: 1; border.color: root.c.bar
                        }
                    }
                    Item {
                        width: Theme.barControlHeight; height: Theme.barControlHeight
                        anchors.verticalCenter: parent.verticalCenter
                        SymbolIcon {
                            anchors.centerIn: parent
                            width: Theme.barIconSize; height: Theme.barIconSize
                            name: "system-shutdown"; category: "actions"
                            ink: root.c.tonePower
                        }
                    }
                }
            }
        }
    }
    MouseArea {
        anchors.fill: parent
        onClicked: Picker.close()
    }
}
