pragma ComponentBehavior: Bound
import QtQuick

// Organic 4-Stem System Pulse (DESIGN.md §6.1): four slender vertical ink stems reflecting
// CPU, GPU, MEM and DSK load without permanent % readouts on the bar. Heights breathe smoothly
// along Theme.springs.glide in calm neutral ink, shifting colour only on warning/critical
// severity (or mineral primary while the System sheet is open). Hovering shows exact figures
// in a Hint; clicking toggles the 4-Ring System sheet.
Item {
    id: root
    height: Theme.barHeight
    implicitWidth: pill.implicitWidth
    width: implicitWidth
    property string activeTab: ""
    signal requested(string key)
    readonly property var keys: ["CPU", "GPU", "MEM", "DSK"]
    readonly property bool selected: activeTab.length > 0

    function centerFor(key: string): real {
        return width / 2;
    }
    function valueFor(key: string): string {
        return key === "CPU" ? Metrics.cpu
            : key === "GPU" ? Metrics.gpu
            : key === "MEM" ? Metrics.memory
            : Metrics.disk;
    }
    function fractionOf(value: string): real {
        const m = String(value || "").match(/^(\d+(?:\.\d+)?)%/);
        return m ? Math.max(0, Math.min(1, Number(m[1]) / 100)) : 0;
    }
    function preferredKey(): string {
        if (activeTab.length) return activeTab;
        const flagged = keys.find(k => Metrics.severityFor(k) === "critical")
            || keys.find(k => Metrics.severityFor(k) === "warning");
        return flagged || "CPU";
    }

    readonly property string summaryText: "CPU " + Metrics.cpu + " · GPU " + Metrics.gpu + " · MEM " + Metrics.memory + " · DSK " + Metrics.disk

    Item {
        id: pill
        anchors.centerIn: parent
        implicitWidth: stemsRow.width + 20
        width: implicitWidth
        height: 28
        Spring { id: press; value: 1; target: 1; epsilon: .0005 }
        scale: press.value

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: root.selected ? Theme.fade(Theme.palette.primary, Theme.selectedAlpha)
                : Theme.fade(Theme.palette.text, mouse.pressed ? Theme.pressedAlpha : mouse.containsMouse ? Theme.hoverAlpha : 0)
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
        }

        Row {
            id: stemsRow
            anchors.centerIn: parent
            height: 16
            spacing: 4
            Repeater {
                id: stems
                model: root.keys
                delegate: Item {
                    id: stemSlot
                    required property string modelData
                    readonly property string raw: root.valueFor(modelData)
                    readonly property string severity: Metrics.severityFor(modelData)
                    readonly property real targetHeight: 4 + 12 * root.fractionOf(raw)
                    width: 2.5
                    height: stemsRow.height

                    property bool seeded: false
                    Spring { id: stemSpring; value: 4; target: 4; epsilon: .05 }
                    Component.onCompleted: { stemSpring.jump(targetHeight); seeded = true; }
                    onTargetHeightChanged: if (seeded) stemSpring.to(targetHeight, Theme.springs.glide); else stemSpring.jump(targetHeight)

                    Rectangle {
                        anchors.bottom: parent.bottom
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 2.5
                        height: Math.max(3, Math.min(stemsRow.height, stemSpring.value))
                        radius: width / 2
                        color: stemSlot.severity === "critical" ? Theme.palette.critical
                            : stemSlot.severity === "warning" ? Theme.palette.warning
                            : root.selected ? (root.activeTab === stemSlot.modelData ? Theme.palette.primary : Theme.fade(Theme.palette.primary, .58))
                            : Theme.fade(Theme.palette.text, mouse.containsMouse ? .78 : .52)
                        Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionIsland } }
                    }
                }
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: press.to(.96, Theme.springs.press)
        onReleased: press.to(1, Theme.springs.press)
        onCanceled: press.to(1, Theme.springs.press)
        onClicked: root.requested(root.preferredKey())
    }

    Hint {
        owner: root
        requested: mouse.containsMouse && !root.selected
        text: root.summaryText
    }

    Accessible.role: Accessible.Button
    Accessible.name: "System · " + root.summaryText
    Accessible.onPressAction: root.requested(root.preferredKey())
}
