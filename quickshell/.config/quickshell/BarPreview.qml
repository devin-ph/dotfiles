pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import "Palette.js" as Palette

// Borderless Shoji Top Bar Preview (DESIGN.md §6.1 & §6.3): mirrors Bar.qml verbatim over the
// wallpaper picker's backdrop, live-tinted by the hovered/selected wallpaper's Semantic palette
// and Polarity (Picker.paletteOf). Full-width 40 px Shoji veil flush at the top edge with a
// 7 px feathered Ma mist bottom edge, clean pill workspaces (zero glow), 4-stem System pulse,
// Living Centrepiece clock/media, and right-zone control cluster. Takes no input: clicking
// anywhere closes the picker.
Item {
    id: root
    required property ShellScreen screen
    required property Item frost
    // Off while the picker opens, closes or is hidden: a new palette shows at once.
    property bool animated: false
    height: Theme.barHeight

    readonly property var target: Picker.paletteOf(Picker.backdrop, Picker.paletteRevision)
    property var from: null
    property var to: null
    property real progress: 1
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
    readonly property real beat: clock.date.getSeconds() % 2 ? .50 : 1
    readonly property string shortDate: clock.date.toLocaleDateString(Qt.locale(), "ddd d")

    function metricFraction(key: string): real {
        const raw = key === "CPU" ? Metrics.cpu : key === "GPU" ? Metrics.gpu
            : key === "MEM" ? Metrics.memory : Metrics.disk;
        const m = String(raw || "").match(/^(\d+(?:\.\d+)?)%/);
        return m ? Math.max(0, Math.min(1, Number(m[1]) / 100)) : 0;
    }

    // Blurred backdrop strip under the continuous Shoji veil.
    FrostPatch {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: Theme.barHeight - 7
        backdrop: root.frost
        radius: 0
        area: Qt.rect(0, 0, root.width, Theme.barHeight - 7)
    }

    // Continuous edge-to-edge Shoji veil body (flush top/sides, zero hard border).
    GlassSurface {
        id: barVeil
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: Theme.barHeight - 7
        material: "veil"
        radius: 0
        border.width: 0
        opticalRim: false
        grain: true
        color: root.c.veil
    }

    // Feathered Ma (間) mist bottom edge (7 px vertical fade).
    Rectangle {
        anchors.top: barVeil.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: 7
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: root.c.veil }
            GradientStop { position: 0.45; color: Theme.fade(root.c.veil, root.c.veil.a * 0.42) }
            GradientStop { position: 1.0; color: Theme.fade(root.c.veil, 0.0) }
        }
    }

    // Three balanced zones matching Bar.qml.
    Item {
        id: barContent
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16

        // Left zone: clean full-pill WorkspaceIndicator + ink divider + 4-stem System pulse.
        Row {
            id: leftZone
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            height: Theme.barHeight
            spacing: 12

            Row {
                anchors.verticalCenter: parent.verticalCenter
                height: Theme.barHeight
                Repeater {
                    model: root.workspaces
                    delegate: Item {
                        id: slot
                        required property var modelData
                        readonly property int marker: modelData.active ? 24 : 8
                        width: marker + 7
                        height: Theme.barHeight
                        Rectangle {
                            anchors.centerIn: parent
                            width: slot.marker
                            height: 8
                            radius: height / 2
                            color: slot.modelData.urgent ? root.c.critical
                                : slot.modelData.active ? root.c.primary
                                : Theme.fade(root.c.text, slot.modelData.toplevels.values.length > 0 ? .56 : .24)
                        }
                    }
                }
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 1; height: 14; radius: .5
                color: Theme.fade(root.c.text, .12)
            }

            // 4-stem System pulse.
            Item {
                anchors.verticalCenter: parent.verticalCenter
                width: stemsRow.width + 20
                height: 28
                Row {
                    id: stemsRow
                    anchors.centerIn: parent
                    height: 16
                    spacing: 4
                    Repeater {
                        model: ["CPU", "GPU", "MEM", "DSK"]
                        delegate: Item {
                            id: stemSlot
                            required property string modelData
                            readonly property string severity: Metrics.severityFor(modelData)
                            width: 2.5
                            height: stemsRow.height
                            Rectangle {
                                anchors.bottom: parent.bottom
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: 2.5
                                height: Math.max(3, Math.min(stemsRow.height, 4 + 12 * root.metricFraction(stemSlot.modelData)))
                                radius: width / 2
                                color: stemSlot.severity === "critical" ? root.c.critical
                                    : stemSlot.severity === "warning" ? root.c.warning
                                    : Theme.fade(root.c.text, .52)
                            }
                        }
                    }
                }
            }
        }

        // Middle zone: Living Centrepiece — Clock + short locale date (+ Media ribbon while playing).
        Row {
            id: centerZone
            anchors.centerIn: parent
            height: Theme.barHeight
            spacing: 0

            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 0
                UiText {
                    text: Qt.formatDateTime(clock.date, "HH")
                    role: "clock"; color: root.c.bright
                    anchors.verticalCenter: parent.verticalCenter
                }
                UiText {
                    text: ":"
                    role: "clock"; color: Theme.fade(root.c.text, .68)
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.verticalCenterOffset: -1
                    leftPadding: 1; rightPadding: 1
                    opacity: root.beat
                    Behavior on opacity { NumberAnimation { duration: 450; easing.type: Easing.InOutSine } }
                }
                UiText {
                    text: Qt.formatDateTime(clock.date, "mm")
                    role: "clock"; color: root.c.bright
                    anchors.verticalCenter: parent.verticalCenter
                }
                UiText {
                    text: "·"
                    role: "body"; color: Theme.fade(root.c.muted, .75)
                    leftPadding: 7; rightPadding: 7
                    anchors.verticalCenter: parent.verticalCenter
                }
                UiText {
                    text: root.shortDate
                    role: "body"; color: root.c.muted
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            Item {
                visible: Media.playing
                anchors.verticalCenter: parent.verticalCenter
                width: 13; height: 14
                Rectangle {
                    anchors.centerIn: parent
                    width: 1; height: 14; radius: .5
                    color: Theme.fade(root.c.text, .12)
                }
            }

            MediaButton {
                visible: Media.playing
                anchors.verticalCenter: parent.verticalCenter
                hoverEnabled: false
                allowHint: false
                ink: root.c.text
                accent: root.c.primary
                maxTextWidth: 240
            }
        }

        // Right zone: Recording, IME, ControlCluster (neutral ink), Bell, Power.
        Row {
            id: rightZone
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            height: Theme.barHeight
            spacing: 0

            RecordingButton {
                visible: Recorder.recording
                hoverEnabled: false
                anchors.verticalCenter: parent.verticalCenter
            }
            Item {
                visible: Fcitx.available
                width: Theme.barControlHeight; height: Theme.barControlHeight
                anchors.verticalCenter: parent.verticalCenter
                UiText {
                    anchors.centerIn: parent
                    text: Fcitx.code; role: "label"
                    color: Fcitx.active ? root.c.text : root.c.muted
                }
            }
            Item {
                visible: Mixer.listening.length > 0
                width: Theme.barControlHeight; height: Theme.barControlHeight
                anchors.verticalCenter: parent.verticalCenter
                readonly property bool off: Mixer.micMuted
                SymbolIcon {
                    anchors.centerIn: parent
                    width: Theme.barIconSize; height: Theme.barIconSize
                    name: parent.off ? "local/microphone-slash" : "local/microphone"
                    ink: parent.off ? root.c.muted : root.c.text
                }
            }
            Item {
                width: Theme.barControlHeight; height: Theme.barControlHeight
                anchors.verticalCenter: parent.verticalCenter
                SymbolIcon {
                    anchors.centerIn: parent
                    width: Theme.barIconSize; height: Theme.barIconSize
                    name: Mixer.outputIcon
                    ink: Mixer.muted(Mixer.output) ? root.c.muted : root.c.text
                }
            }
            Item {
                width: Theme.barControlHeight; height: Theme.barControlHeight
                anchors.verticalCenter: parent.verticalCenter
                SymbolIcon {
                    anchors.centerIn: parent
                    width: Theme.barIconSize; height: Theme.barIconSize
                    name: Connectivity.icon
                    ink: Connectivity.connected || (!Connectivity.wired && Connectivity.wifiBusy) ? root.c.text : root.c.muted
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
                    ink: Battery.severity === "critical" ? root.c.critical
                        : Battery.severity === "warning" ? root.c.warning
                        : Battery.plugged ? root.c.success
                        : root.c.text
                }
            }
            Item {
                width: Theme.barControlHeight; height: Theme.barControlHeight
                anchors.verticalCenter: parent.verticalCenter
                SymbolIcon {
                    anchors.centerIn: parent
                    width: Theme.barIconSize; height: Theme.barIconSize
                    name: Notifications.dnd ? "status/notifications-disabled" : "legacy/preferences-system-notifications"
                    ink: Notifications.dnd ? root.c.muted : root.c.text
                }
                Rectangle {
                    visible: Notifications.count > 0 && !Notifications.dnd
                    width: 5; height: 5; radius: 2.5
                    x: parent.width - 11; y: 6
                    color: root.c.primary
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
                    ink: root.c.muted
                }
            }
        }
    }

    MouseArea {
        anchors.fill: parent
        onClicked: Picker.close()
    }
}
