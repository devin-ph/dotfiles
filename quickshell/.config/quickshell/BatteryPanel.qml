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
    BatteryChart { width: parent.width; tone: root.tone }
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
                onClicked: Battery.setLimitOn(!Battery.limitOn)
            }
        }
    }
}
