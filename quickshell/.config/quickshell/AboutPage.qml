pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// Settings' About page, in two read-only cards (SystemInfo reads them):
// - Hardware: device model, processor, every GPU (without waking a sleeping dGPU), memory and
//   root disk usage, with a Copy button for the whole summary.
// - System: OS, kernel, Hyprland version and live uptime.
Column {
    id: root
    property Item keyScope: null
    property bool copied: false
    spacing: 22
    visible: SystemInfo.loaded

    Component.onCompleted: SystemInfo.refresh()
    Connections {
        target: Settings
        function onOnScreenChanged(): void { if (Settings.onScreen) SystemInfo.refresh(); }
    }
    Timer {
        interval: 30000; repeat: true
        running: Settings.onScreen
        onTriggered: SystemInfo.refreshUptime()
    }
    Timer { id: copiedReset; interval: 1600; onTriggered: root.copied = false }

    readonly property var hardwareRows: [
        {title: "Device", lines: SystemInfo.device ? [SystemInfo.device] : [], numeric: false},
        {title: "Processor", lines: SystemInfo.cpu ? [SystemInfo.cpu] : [], numeric: false},
        {title: "Graphics", lines: SystemInfo.gpus || [], numeric: false},
        {title: "Memory", lines: SystemInfo.memory ? [SystemInfo.memory] : [], numeric: true},
        {title: "Disk", lines: SystemInfo.disk ? [SystemInfo.disk] : [], numeric: true}
    ].filter(r => r.lines.length > 0)

    readonly property var systemRows: [
        {title: "OS", value: SystemInfo.os, numeric: false},
        {title: "Kernel", value: SystemInfo.kernel, numeric: true},
        {title: "Hyprland", value: SystemInfo.hyprland, numeric: true},
        {title: "Uptime", value: SystemInfo.uptime, numeric: true}
    ].filter(r => r.value.length > 0)

    SettingsCard {
        title: "Hardware"
        visible: root.hardwareRows.length > 0
        trailing: Component {
            LabelButton {
                implicitHeight: 28; padding: 5
                symbolSize: 14; contentGap: 6
                symbol: root.copied ? "local/check" : "local/copy"
                label: root.copied ? "Copied" : "Copy"
                ink: root.copied ? Theme.palette.success : hovered ? Theme.palette.bright : Theme.palette.muted
                hint: root.copied ? "" : "Copy system info"
                Accessible.name: "Copy system info"
                Keys.forwardTo: root.keyScope ? [root.keyScope] : []
                onClicked: SystemInfo.copy(ok => { if (ok) { root.copied = true; copiedReset.restart(); } })
                HoverHandler { cursorShape: Qt.PointingHandCursor }
            }
        }
        Repeater {
            model: root.hardwareRows
            delegate: SettingsRow {
                id: hwRow
                required property var modelData
                required property int index
                divider: index > 0
                rowHeight: modelData.lines.length > 1 ? 26 + modelData.lines.length * 18 : 42
                title: modelData.title
                titleColor: Theme.palette.muted
                ColumnLayout {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2
                    Repeater {
                        model: hwRow.modelData.lines
                        delegate: UiText {
                            required property string modelData
                            Layout.alignment: Qt.AlignRight
                            Layout.maximumWidth: Math.max(120, hwRow.width * .68)
                            horizontalAlignment: Text.AlignRight
                            text: modelData
                            numeric: hwRow.modelData.numeric
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }

    SettingsCard {
        title: "System"
        visible: root.systemRows.length > 0
        Repeater {
            model: root.systemRows
            delegate: SettingsRow {
                id: sysRow
                required property var modelData
                required property int index
                divider: index > 0
                rowHeight: 42
                title: modelData.title
                titleColor: Theme.palette.muted
                UiText {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, Math.max(120, sysRow.width * .68))
                    horizontalAlignment: Text.AlignRight
                    text: sysRow.modelData.value
                    numeric: sysRow.modelData.numeric
                    elide: Text.ElideRight
                }
            }
        }
    }
}
