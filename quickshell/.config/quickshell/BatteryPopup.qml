pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower

PopupSheet {
    id: root
    tone: Theme.palette.toneBattery
    title: "Battery & performance"
    readonly property bool charging: Battery.state === UPowerDeviceState.Charging
    // A low battery's status colour overrides the tone, except on the solid disc of a charging one.
    readonly property color chargeColor: Battery.low ? Battery.ink : root.tone
    onOpened: { Performance.refresh(); Brightness.refresh(); }
    sheetBody: Column {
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
        // Stored energy and power draw.
        RowLayout {
            width: parent.width; spacing: Theme.gap
            visible: Battery.available
            Repeater {
                model: [
                    {label: "Energy", value: Battery.available ? Battery.device.energy.toFixed(1) + " Wh" : "n/a"},
                    {label: "Power", value: Battery.available ? Math.abs(Battery.device.changeRate).toFixed(1) + " W" : "n/a"}
                ]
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
        // Full charge: the charge limit lifted to 100% until the charger is unplugged.
        Card {
            width: parent.width
            padding: 10
            visible: Battery.limitAvailable
            symbol: "local/battery-full"
            title: "Full charge"
            tone: Battery.fullCharge ? root.tone : Theme.palette.text; filled: Battery.fullCharge
            trailing: Component {
                ToggleSwitch {
                    Keys.forwardTo: [root.keyScope]
                    accent: root.tone
                    // Follows the limit actually written, not the click.
                    checkable: false
                    checked: Battery.fullCharge
                    Accessible.name: "Full charge · " + (Battery.fullCharge ? "on" : "off")
                    onClicked: Battery.setFullCharge(!Battery.fullCharge)
                }
            }
        }
        // The display brightness: the screen is the battery's largest draw, so it sits here.
        Card {
            width: parent.width
            padding: 10
            visible: Brightness.available
            Column {
                width: parent.width; spacing: 4
                RowLayout {
                    width: parent.width; spacing: 10
                    Rectangle {
                        Layout.preferredWidth: 30; Layout.preferredHeight: 30; radius: 15
                        color: Theme.fade(root.tone, .14)
                        SymbolIcon { anchors.centerIn: parent; width: 16; height: 16; name: "display-brightness"; ink: root.tone }
                    }
                    ControlSlider {
                        id: brightness
                        Keys.forwardTo: [root.keyScope]
                        Layout.fillWidth: true; implicitHeight: 30
                        accent: root.tone
                        enabled: Brightness.available; from: 1
                        level: Brightness.percent; context: Brightness.device
                        Accessible.name: "Display brightness"
                        onCommitted: percent => Brightness.setPercent(percent)
                    }
                    UiText {
                        Layout.preferredWidth: 38; horizontalAlignment: Text.AlignRight
                        text: Brightness.available ? Math.round(brightness.pressed ? brightness.value : Brightness.percent) + "%" : "n/a"
                        role: "label"; numeric: true; color: Theme.palette.bright
                    }
                }
                UiText {
                    width: parent.width
                    text: Brightness.error; visible: text.length > 0
                    color: Theme.palette.warning; role: "supporting"; wrapMode: Text.Wrap
                }
            }
        }
        Column {
            width: parent.width; spacing: Theme.gap
            visible: Performance.available
            GridLayout {
                width: parent.width
                columns: 3; rowSpacing: Theme.gap; columnSpacing: Theme.gap
                Repeater { model: Performance.profiles; delegate: ProfileTile { tone: root.tone; Keys.forwardTo: [root.keyScope] } }
            }
            UiText { width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight; visible: Performance.degraded.length > 0; text: Performance.degraded; color: Theme.palette.warning; role: "supporting" }
        }
    }
}
