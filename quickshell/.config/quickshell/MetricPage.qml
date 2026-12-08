pragma ComponentBehavior: Bound
import QtQuick

// Single detail card inside the Option B 4-Ring System Sheet (DESIGN.md §6.4):
// borderless tonal Washi card showing hardware/device name (with quiet Ma whitespace on the
// top-right, never duplicating ring figures), smooth cubic-spline ink history curve (with thin
// disk usage bar for DSK), and only 2 essential, non-duplicated readouts below.
Rectangle {
    id: metric
    property string key: "CPU"
    readonly property color tone: Theme.metricTone(key)
    readonly property string reading: key === "CPU" ? Metrics.cpu : key === "GPU" ? Metrics.gpu : key === "MEM" ? Metrics.memory : Metrics.disk
    readonly property string details: key === "CPU" ? Metrics.cpuHint : key === "GPU" ? Metrics.gpuHint : key === "MEM" ? Metrics.memoryHint : Metrics.diskHint
    readonly property string severity: Metrics.severityFor(key)
    readonly property color readingTone: severity === "critical" ? Theme.palette.critical : severity === "warning" ? Theme.palette.warning : tone

    readonly property string deviceTitle: key === "CPU" ? Metrics.cpuName
        : key === "GPU" ? Metrics.gpuName
        : key === "MEM" ? "Memory"
        : "Root Storage"

    function firstMatch(text: string, pattern: var): string {
        const m = String(text || "").match(pattern);
        return m ? m[1].trim() : "";
    }

    readonly property real loadPercent: {
        const m = String(reading || "").match(/^(\d+(?:\.\d+)?)%/);
        return m ? Number(m[1]) : 0;
    }

    // Essential, non-duplicated hardware readouts per metric (never repeating ring sub-readings).
    readonly property var specs: {
        if (key === "CPU") {
            const temp = firstMatch(details, /Temperature[^:]*:\s*([\d.]+)\s*°C/i);
            return [
                {label: "Temperature", value: temp ? Math.round(Number(temp)) + "°C" : "n/a"}
            ];
        }
        if (key === "GPU") {
            const temp = firstMatch(details, /Temperature[^:]*:\s*([\d.]+)\s*°C/i);
            const vram = firstMatch(details, /VRAM:\s*([^\n]+)/i);
            const out = [{label: "Temperature", value: temp ? Math.round(Number(temp)) + "°C" : "n/a"}];
            if (vram) out.push({label: "VRAM", value: vram});
            return out;
        }
        if (key === "MEM") {
            const swap = String(details || "").match(/Swap:\s*([\d.]+\s*GiB)/i);
            return [
                {label: "Swap", value: swap ? swap[1] : "0.0 GiB"}
            ];
        }
        const cap = String(details || "").match(/Disk \/:\s*([\d.]+\s*GiB)\s*\/\s*([\d.]+\s*GiB)/i);
        const avail = firstMatch(details, /Available:\s*([\d.]+\s*GiB)/i);
        return [
            {label: "Free", value: avail || "n/a"},
            {label: "Used", value: cap ? cap[1] + " / " + cap[2] : "n/a"}
        ];
    }

    radius: Theme.cardRadius
    color: Theme.palette.card
    implicitHeight: body.implicitHeight + 28

    Column {
        id: body
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 14
        spacing: 10

        // Header: hardware/device name on the left; top-right stays quiet Ma whitespace.
        UiText {
            width: parent.width
            elide: Text.ElideRight
            text: metric.deviceTitle
            role: "label"
            strong: true
            color: Theme.palette.bright
        }

        // Smooth cubic-spline ink history curve (0-100% utilization for CPU, GPU, MEM & DSK).
        MetricChart {
            width: parent.width
            implicitHeight: 82
            series: [{values: Metrics.historyFor(metric.key), color: metric.readingTone}]
            capacity: Math.ceil(Metrics.historySpan / (metric.key === "GPU" ? 5000 : 2000)) + 1
            maximum: 100
        }

        // Delicate 1 px ink divider separating curve from readouts.
        Rectangle {
            width: parent.width
            height: 1
            color: Theme.palette.divider
        }

        // 2 essential non-duplicated readouts in Maple Mono.
        Row {
            id: specsRow
            width: parent.width
            spacing: 12
            readonly property int count: Math.max(1, metric.specs.length)
            readonly property real colWidth: (width - spacing * (count - 1)) / count
            Repeater {
                model: metric.specs
                delegate: Column {
                    id: specCol
                    required property var modelData
                    width: specsRow.colWidth
                    spacing: 2
                    UiText {
                        width: parent.width
                        text: specCol.modelData.label
                        role: "caption"
                        color: Theme.palette.muted
                        elide: Text.ElideRight
                    }
                    UiText {
                        width: parent.width
                        text: specCol.modelData.value
                        role: "body"
                        numeric: true
                        strong: true
                        color: Theme.palette.bright
                        elide: Text.ElideRight
                    }
                }
            }
        }
    }
}
