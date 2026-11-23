pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower

PopupSheet {
    id: root
    tone: Theme.palette.toneBattery
    title: "Battery & performance"
    surfaceWidth: 388
    readonly property color chargeColor: Battery.severity !== "normal" ? Battery.ink : Battery.state === UPowerDeviceState.Charging ? Theme.palette.charging : root.tone
    onOpened: Performance.refresh()
    sheetBody: Column {
        spacing: 14
        // Hero: the charge as a large figure beside its icon, with the state and estimate.
        RowLayout {
            width: parent.width; spacing: 14
            visible: Battery.available
            Rectangle {
                Layout.preferredWidth: 52; Layout.preferredHeight: 52; radius: 16
                color: Theme.fade(root.chargeColor, .14)
                SymbolIcon { anchors.centerIn: parent; name: Battery.icon; width: 26; height: 26; ink: root.chargeColor }
            }
            Column {
                Layout.fillWidth: true; Layout.minimumWidth: 0; spacing: 0
                UiText { text: Battery.value; role: "hero"; color: Theme.palette.bright }
                UiText {
                    width: parent.width; elide: Text.ElideRight
                    text: Battery.status + (Battery.estimate !== Battery.status ? " · " + Battery.estimate : "")
                    role: "supporting"
                    color: Battery.severity === "critical" || Battery.severity === "warning" ? Battery.ink : Theme.palette.muted
                }
            }
        }
        // The charge as one continuous bar.
        Rectangle {
            id: charge
            visible: Battery.available
            width: parent.width; height: 8; radius: 4
            color: Theme.fade(Theme.palette.text, .10)
            Rectangle {
                width: Math.max(parent.height, parent.width * Math.max(0, Math.min(100, Battery.percent)) / 100); height: parent.height; radius: 4
                color: root.chargeColor
                Behavior on width { NumberAnimation { duration: Theme.motionIsland; easing.type: Easing.OutQuint } }
                Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionPopup } }
            }
        }
        UiText {
            width: parent.width; wrapMode: Text.Wrap
            visible: Battery.severity === "critical" || Battery.severity === "warning"
            text: Battery.severity === "critical" ? "Critical battery · connect power now" : "Low battery · connect power soon"
            color: Battery.ink; role: "body"; strong: true
        }
        // Two small stats: stored energy and power draw.
        RowLayout {
            width: parent.width; spacing: 8
            visible: Battery.available
            Repeater {
                model: [
                    {label: "Energy", value: Battery.available ? Battery.device.energy.toFixed(1) + " Wh" : "n/a"},
                    {label: "Power", value: Battery.available ? Math.abs(Battery.device.changeRate).toFixed(1) + " W" : "n/a"}
                ]
                Rectangle {
                    required property var modelData
                    Layout.fillWidth: true; Layout.preferredWidth: 1
                    implicitHeight: 50; radius: Theme.controlRadius + 2
                    color: Theme.palette.card
                    Column {
                        anchors.left: parent.left; anchors.leftMargin: 10; anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        UiText { text: modelData.label; role: "overline" }
                        UiText { text: modelData.value; role: "label"; numeric: true; color: Theme.palette.bright }
                    }
                }
            }
        }
        // Full charge this time: the charge limit lifted to 100% until the charger is unplugged.
        Card {
            width: parent.width
            padding: 10
            visible: Battery.limitAvailable
            symbol: "local/battery-full"
            title: "Full charge this time"
            tone: Battery.fullCharge ? root.tone : Theme.palette.text; filled: Battery.fullCharge
            trailing: Component {
                ToggleSwitch {
                    Keys.forwardTo: [root.keyScope]
                    accent: root.tone
                    // Follows the limit actually written, not the click.
                    checkable: false
                    checked: Battery.fullCharge
                    Accessible.name: "Full charge this time · " + (Battery.fullCharge ? "on" : "off")
                    onClicked: Battery.setFullCharge(!Battery.fullCharge)
                }
            }
        }
        // The display brightness: the screen is the battery's largest draw, so it sits here.
        Column {
            width: parent.width; spacing: 8
            visible: Brightness.available
            UiText { leftPadding: 4; text: "Display"; role: "overline" }
            Rectangle {
                width: parent.width
                implicitHeight: displayRow.implicitHeight + 16 + (brightnessError.visible ? brightnessError.implicitHeight + 4 : 0)
                radius: Theme.controlRadius + 2
                color: Theme.palette.card
                RowLayout {
                    id: displayRow
                    x: 10; y: 8; width: parent.width - 20
                    spacing: 10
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
                    id: brightnessError
                    x: 10; y: displayRow.y + displayRow.height + 4; width: parent.width - 20
                    text: Brightness.error; visible: text.length > 0
                    color: Theme.palette.warning; role: "supporting"; wrapMode: Text.Wrap
                }
            }
        }
        Column {
            width: parent.width; spacing: 8
            visible: Performance.available
            UiText { leftPadding: 4; text: "Performance"; role: "overline" }
            GridLayout {
                width: parent.width
                columns: 3; rowSpacing: 8; columnSpacing: 8
                Repeater { model: Performance.profiles; delegate: ProfileTile { tone: root.tone; Keys.forwardTo: [root.keyScope] } }
            }
            UiText { width: parent.width; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight; visible: Performance.degraded.length > 0; text: Performance.degraded; color: Theme.palette.warning; role: "supporting" }
        }
    }
}
