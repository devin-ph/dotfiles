pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell

// The system sheet, opened from a metric in the left island: one tab per metric. Processor,
// graphics and memory show their last two minutes as a chart with the provider's details;
// the disk shows its usage and a read/write throughput chart.
PopupSheet {
    id: root
    tone: Theme.metricTone(tab)
    property string tab: "CPU"
    title: "System"
    surfaceWidth: 380
    readonly property var tabs: [{key: "CPU", label: "CPU"}, {key: "GPU", label: "GPU"}, {key: "MEM", label: "Memory"}, {key: "DSK", label: "Disk"}]
    readonly property string reading: tab === "CPU" ? Metrics.cpu : tab === "GPU" ? Metrics.gpu : tab === "MEM" ? Metrics.memory : Metrics.disk
    readonly property string details: tab === "CPU" ? Metrics.cpuHint : tab === "GPU" ? Metrics.gpuHint : tab === "MEM" ? Metrics.memoryHint : Metrics.diskHint
    readonly property string severity: Metrics.severityFor(tab)
    // The reading's colour: the metric's tone, or its severity.
    readonly property color readingTone: severity === "critical" ? Theme.palette.critical : severity === "warning" ? Theme.palette.warning : tone
    function open(key: string): void {
        if (visible && tab === key) { visible = false; return; }
        tab = key;
        visible = true;
    }
    // "Label: value" lines of the provider's details, without the name and load lines.
    function rows(text: string): var {
        return text.split("\n").map(line => line.match(/^([^:]+):\s*(.+)$/)).filter(m => m && !/^(Usage|Utilization)$/i.test(m[1].trim()))
            .map(m => ({label: m[1].replace(/\s*\([^)]*\)/, "").trim(), value: m[2].trim()}));
    }
    Connections {
        target: root
        function onNavigationKey(event): void {
            if (event.key !== Qt.Key_Left && event.key !== Qt.Key_Right) return;
            const i = root.tabs.findIndex(t => t.key === root.tab) + (event.key === Qt.Key_Left ? -1 : 1);
            if (i >= 0 && i < root.tabs.length) root.tab = root.tabs[i].key;
            event.accepted = true;
        }
    }
    sheetBody: Column {
        spacing: 14
        SegmentedControl {
            width: parent.width
            model: root.tabs
            current: root.tab
            onChosen: key => root.tab = key
        }
        RowLayout {
            width: parent.width; spacing: Theme.gap
            UiText { Layout.fillWidth: true; Layout.minimumWidth: 0; elide: Text.ElideRight; text: root.tab === "CPU" ? "Processor" : root.tab === "GPU" ? Metrics.gpuBrief.split(" · ")[0] : root.tab === "MEM" ? "Memory" : "Disk"; role: "label"; strong: true; color: Theme.palette.bright }
            UiText { text: root.reading; role: "value"; color: root.readingTone }
        }
        // Processor, graphics, memory: the last two minutes.
        MetricChart {
            width: parent.width
            visible: root.tab !== "DSK"
            series: [{values: Metrics.historyFor(root.tab), color: root.readingTone}]
            capacity: Math.ceil(Metrics.historySpan / (root.tab === "GPU" ? 5000 : 2000)) + 1
            maximum: 100
        }
        // Disk: usage, then throughput.
        Column {
            width: parent.width; spacing: 12
            visible: root.tab === "DSK"
            Rectangle {
                width: parent.width; height: 8; radius: 4
                color: Theme.fade(Theme.palette.text, .10)
                Rectangle {
                    width: Math.max(parent.height, parent.width * Math.max(0, Metrics.diskFraction)); height: parent.height; radius: 4
                    color: root.readingTone
                }
            }
            RowLayout {
                width: parent.width; spacing: 14
                UiText { text: "Throughput"; role: "overline"; Layout.fillWidth: true }
                Row {
                    spacing: 5
                    Rectangle { width: 8; height: 8; radius: 4; color: root.tone; anchors.verticalCenter: parent.verticalCenter }
                    UiText { text: "Read " + Metrics.rate(Metrics.diskRead); role: "supporting"; numeric: true }
                }
                Row {
                    spacing: 5
                    Rectangle { width: 8; height: 8; radius: 4; color: Theme.palette.toneDiskWrite; anchors.verticalCenter: parent.verticalCenter }
                    UiText { text: "Write " + Metrics.rate(Metrics.diskWrite); role: "supporting"; numeric: true }
                }
            }
            MetricChart {
                width: parent.width
                series: [{values: Metrics.diskReadHistory, color: root.tone}, {values: Metrics.diskWriteHistory, color: Theme.palette.toneDiskWrite}]
                capacity: Math.ceil(Metrics.historySpan / 2000) + 1
                maximum: 0
            }
        }
        // The provider's details as label/value rows.
        Column {
            width: parent.width; spacing: 6
            Repeater {
                model: root.rows(root.details)
                RowLayout {
                    required property var modelData
                    width: parent ? parent.width : 0
                    UiText { text: modelData.label; role: "body"; color: Theme.palette.muted; Layout.fillWidth: true }
                    UiText { text: modelData.value; role: "body"; numeric: true; color: Theme.palette.text }
                }
            }
        }
        ControlButton {
            width: parent.width
            text: "Open btop"; accent: root.tone
            Keys.forwardTo: [root.keyScope]
            onClicked: { root.visible = false; Quickshell.execDetached(["/usr/bin/kitty", "/usr/bin/btop"]); }
        }
    }
}
