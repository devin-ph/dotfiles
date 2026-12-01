pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower

// The control centre's Battery panel: the charge with its state and the time left, the power
// draw, the energy stored and the battery's health, the last day's charge, and the charge limit.
Column {
    id: root
    property Item keyScope: null
    readonly property color tone: Theme.palette.toneBattery
    readonly property color sheetTone: tone
    readonly property bool charging: Battery.state === UPowerDeviceState.Charging
    // A low battery's status colour overrides the tone, except on the solid disc of a charging one.
    readonly property color chargeColor: Battery.low ? Battery.ink : root.tone
    spacing: Theme.sectionGap
    // Hero: the charge beside its icon, with the state and estimate. Charging is on: the disc is solid.
    RowLayout {
        width: parent.width; spacing: 14
        visible: Battery.available
        Rectangle {
            Layout.preferredWidth: 52; Layout.preferredHeight: 52; radius: 16
            color: root.charging ? root.tone : Theme.fade(root.chargeColor, .14)
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionPopup } }
            SymbolIcon {
                anchors.centerIn: parent; width: 26; height: 26
                name: Battery.icon
                ink: root.charging ? Theme.palette.onAccent : root.chargeColor
            }
        }
        Column {
            Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 0
            UiText { text: Battery.value; role: "hero"; color: Theme.palette.bright }
            UiText {
                width: parent.width; elide: Text.ElideRight
                text: Battery.status + (Battery.estimate !== Battery.status ? " · " + Battery.estimate : "")
                role: "supporting"
                color: Battery.low ? Battery.ink : Theme.palette.muted
            }
        }
    }
    // What only this panel shows: the power draw, the energy stored, and how much of its
    // design capacity the battery still holds.
    RowLayout {
        width: parent.width; spacing: Theme.gap
        visible: Battery.available
        Repeater {
            model: [
                {label: "Power", value: Battery.available ? Battery.power.toFixed(1) + " W" : ""},
                {label: "Energy", value: Battery.available ? Battery.device.energy.toFixed(1) + " Wh" : ""},
                {label: "Health", value: Battery.health >= 0 ? Math.round(Battery.health) + "%" : ""}
            ].filter(stat => stat.value.length > 0)
            Card {
                required property var modelData
                Layout.fillWidth: true; Layout.preferredWidth: 1
                padding: 10
                Column {
                    spacing: 2
                    UiText { text: modelData.label; role: "overline" }
                    UiText { text: modelData.value; role: "label"; numeric: true; color: Theme.palette.bright }
                }
            }
        }
    }
    // The last day's charge, the time on the charger shaded, the hours beneath. Read again as
    // the panel opens and every few minutes while it shows.
    Column {
        id: chart
        width: parent.width; spacing: 4
        visible: Battery.available && Battery.history.length > 1
        Component.onCompleted: Battery.readHistory()
        Timer { interval: 300000; repeat: true; running: chart.visible; onTriggered: Battery.readHistory() }
        MetricChart {
            width: parent.width; implicitHeight: 76
            series: [{values: Battery.history, color: root.tone}]
            capacity: Battery.historySlots
            maximum: 100
            shade: Battery.historyCharging
            shadeColor: root.tone
        }
        // Every six hours on the clock, placed where it falls; the locale says 6 AM or 06:00.
        Item {
            id: hours
            width: parent.width; height: 14
            readonly property bool twelveHour: /a/i.test(Qt.locale().timeFormat(Locale.ShortFormat).replace(/'[^']*'/g, ""))
            readonly property var marks: {
                const end = Battery.historyEnd, start = end - Battery.historySpan, out = [];
                if (!(end > 0)) return out;
                // The first full hour after the start that falls on a multiple of six.
                const first = new Date(start * 1000);
                first.setMinutes(0, 0, 0);
                do first.setHours(first.getHours() + 1); while (first.getHours() % 6);
                for (let d = first; d.getTime() / 1000 < end; d = new Date(d.getTime() + 6 * 3600 * 1000))
                    out.push({at: (d.getTime() / 1000 - start) / Battery.historySpan, text: Qt.formatTime(d, twelveHour ? "h AP" : "HH:mm")});
                return out;
            }
            Repeater {
                model: hours.marks
                delegate: UiText {
                    required property var modelData
                    x: Math.max(0, Math.min(hours.width - width, hours.width * modelData.at - width / 2))
                    text: modelData.text; role: "caption"; numeric: true
                }
            }
        }
    }
    // Charge limit: off, the battery charges to 100%; on, it stops at 80%.
    Card {
        width: parent.width
        padding: 10
        visible: Battery.limitAvailable
        // The heart the bar's battery wears while held at the limit.
        symbol: "local/heart"
        title: "Charge limit"
        subtitle: "Stops at " + Battery.chargeLimit + "%"
        tone: Battery.limitOn ? root.tone : Theme.palette.text; filled: Battery.limitOn
        trailing: Component {
            ToggleSwitch {
                Keys.forwardTo: root.keyScope ? [root.keyScope] : []
                accent: root.tone
                // Follows the limit actually written, not the click.
                checkable: false
                checked: Battery.limitOn
                Accessible.name: "Charge limit · " + (Battery.limitOn ? "on" : "off")
                onClicked: Battery.setChargeLimit(!Battery.limitOn)
            }
        }
    }
}
