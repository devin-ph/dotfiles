pragma ComponentBehavior: Bound
import QtQuick
import Quickshell

// The left island's metrics: an icon in the metric's own tone and a percentage each, centred in
// its control; warning and critical readings take the status colour instead. Hovering one shows a one-line summary; clicking opens the system sheet on its
// tab, and the island's highlight slides to the metric on show.
Item {
    id: root
    height: Theme.barHeight
    implicitWidth: row.implicitWidth
    width: implicitWidth
    property string activeTab: ""
    signal requested(string key)
    readonly property var keys: ["CPU", "GPU", "MEM", "DSK"]
    function centerFor(key: string): real {
        const item = metrics.itemAt(keys.indexOf(key));
        return item ? item.mapToItem(root, item.width / 2, 0).x : 0;
    }
    readonly property Item litItem: activeTab ? metrics.itemAt(keys.indexOf(activeTab)) : null
    IslandHighlight {
        key: root.litItem ? root.activeTab : ""
        leftEdge: root.litItem ? root.litItem.x : 0
        rightEdge: root.litItem ? root.litItem.x + root.litItem.width : 0
        y: (root.height - height) / 2
        tone: lit ? Theme.metricTone(lit) : Theme.palette.primary
        down: !!root.litItem && root.litItem.down
    }
    Row {
        id: row
        height: root.height
        Repeater {
            id: metrics
            // Stable delegates retain hover/focus while the providers update.
            model: root.keys
            delegate: ControlButton {
                id: metric
                required property string modelData
                readonly property string severity: Metrics.severityFor(modelData)
                // The metric's own tone; the system sheet's tab and chart share it.
                readonly property color hue: Theme.metricTone(modelData)
                readonly property color tone: severity === "critical" ? Theme.palette.critical : severity === "warning" ? Theme.palette.warning : Theme.palette.text
                value: modelData === "CPU" ? Metrics.cpu : modelData === "GPU" ? Metrics.gpu : modelData === "MEM" ? Metrics.memory : Metrics.disk
                compact: true; islandHighlight: true
                implicitWidth: 60; implicitHeight: Theme.barControlHeight
                anchors.verticalCenter: parent.verticalCenter
                padding: 4
                ink: tone
                accent: hue
                selected: root.activeTab === modelData
                hint: Metrics.briefFor(modelData)
                Accessible.name: hint + " · " + value + (severity !== "normal" ? " · " + severity : "")
                onClicked: root.requested(modelData)
                contentItem: Item {
                    Row {
                        anchors.centerIn: parent
                        spacing: 6
                        SymbolIcon {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Theme.barIconSize; height: Theme.barIconSize
                            name: "local/metric-" + ({CPU: "cpu", GPU: "gpu", MEM: "memory", DSK: "disk"})[metric.modelData]
                            ink: metric.severity === "normal" ? metric.hue : metric.tone
                            filled: metric.selected
                        }
                        UiText {
                            anchors.verticalCenter: parent.verticalCenter
                            text: metric.value || "n/a"; numeric: true
                            color: metric.selected && metric.severity === "normal" ? Theme.palette.bright : metric.tone
                        }
                    }
                }
            }
        }
    }
}
