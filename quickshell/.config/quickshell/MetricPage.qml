pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// One page of the system sheet (SystemPopup): a metric's name and reading, then the last two
// minutes as a chart (processor, graphics, memory) or the disk's usage and what it reads and
// writes, then the provider's details.
Column {
    id: metric
    property string key: "CPU"
    readonly property color tone: Theme.metricTone(key)
    readonly property string reading: key === "CPU" ? Metrics.cpu : key === "GPU" ? Metrics.gpu : key === "MEM" ? Metrics.memory : Metrics.disk
    readonly property string details: key === "CPU" ? Metrics.cpuHint : key === "GPU" ? Metrics.gpuHint : key === "MEM" ? Metrics.memoryHint : Metrics.diskHint
    readonly property string severity: Metrics.severityFor(key)
    // The reading's colour: the metric's tone, or its severity.
    readonly property color readingTone: severity === "critical" ? Theme.palette.critical : severity === "warning" ? Theme.palette.warning : tone
    spacing: Theme.sectionGap
    // "Label: value" lines of the provider's details, without the name and load lines.
    function rows(text: string): var {
        return text.split("\n").map(line => line.match(/^([^:]+):\s*(.+)$/)).filter(m => m && !/^(Usage|Utilization)$/i.test(m[1].trim()))
            .map(m => ({label: m[1].replace(/\s*\([^)]*\)/, "").trim(), value: m[2].trim()}));
    }
    RowLayout {
        width: parent.width; spacing: Theme.gap
        UiText { Layout.fillWidth: true; Layout.minimumWidth: 0; elide: Text.ElideRight; text: metric.key === "CPU" ? Metrics.cpuName : metric.key === "GPU" ? Metrics.gpuName : metric.key === "MEM" ? "Memory" : "Disk"; role: "label"; strong: true; color: Theme.palette.bright }
        UiText { text: metric.reading; role: "value"; color: metric.readingTone }
    }
    // Processor, graphics, memory: the last two minutes.
    MetricChart {
        width: parent.width
        visible: metric.key !== "DSK"
        series: [{values: Metrics.historyFor(metric.key), color: metric.readingTone}]
        capacity: Math.ceil(Metrics.historySpan / (metric.key === "GPU" ? 5000 : 2000)) + 1
        maximum: 100
    }
    // Disk: usage, then reads and writes.
    Column {
        width: parent.width; spacing: 12
        visible: metric.key === "DSK"
        Rectangle {
            width: parent.width; height: 8; radius: 4
            color: Theme.fade(Theme.palette.text, .10)
            Rectangle {
                width: Math.max(parent.height, parent.width * Math.max(0, Metrics.diskFraction)); height: parent.height; radius: 4
                color: metric.readingTone
            }
        }
        RowLayout {
            width: parent.width; spacing: 14
            Row {
                spacing: 5
                Rectangle { width: 8; height: 8; radius: 4; color: metric.tone; anchors.verticalCenter: parent.verticalCenter }
                UiText { text: "Read " + Metrics.rate(Metrics.diskRead); role: "supporting"; numeric: true }
            }
            Item { Layout.fillWidth: true }
            Row {
                spacing: 5
                Rectangle { width: 8; height: 8; radius: 4; color: Theme.palette.toneDiskWrite; anchors.verticalCenter: parent.verticalCenter }
                UiText { text: "Write " + Metrics.rate(Metrics.diskWrite); role: "supporting"; numeric: true }
            }
        }
        MetricChart {
            width: parent.width
            series: [{values: Metrics.diskReadHistory, color: metric.tone}, {values: Metrics.diskWriteHistory, color: Theme.palette.toneDiskWrite}]
            capacity: Math.ceil(Metrics.historySpan / 2000) + 1
            maximum: 0
        }
    }
    // The provider's details as label/value rows.
    Column {
        width: parent.width; spacing: 6
        Repeater {
            model: metric.rows(metric.details)
            RowLayout {
                required property var modelData
                width: parent ? parent.width : 0
                UiText { text: modelData.label; role: "body"; color: Theme.palette.muted; Layout.fillWidth: true }
                UiText { text: modelData.value; role: "body"; numeric: true; color: Theme.palette.text }
            }
        }
    }
}
