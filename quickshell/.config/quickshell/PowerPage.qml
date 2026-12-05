pragma ComponentBehavior: Bound
import QtQuick

// Settings' Power page, in cards:
// - Battery, a day or a week beside its title: the charge over that time, then the battery's
//   health, its capacity now and new, and its model.
// - The charge limit's switch (the Battery panel has it too).
// - Performance: the profile plugged in and on battery, and Power saver when the battery is low;
//   the main page and the Fn key change the profile by hand until the next plug or unplug.
// - When the lid closes, plugged in and on battery; what the power button does (PowerButtons).
// A card shows only where the machine has what it holds.
Column {
    id: root
    property Item keyScope: null
    readonly property color sheetTone: Theme.palette.toneBattery
    property bool week: false
    readonly property var profileChoices: Performance.profiles.filter(p => Performance.supported(p.key))
        .map(p => ({key: p.key, label: p.label, icon: p.symbol}))
    spacing: 22
    Component.onCompleted: Performance.refresh()

    SettingsCard {
        title: "Battery"
        visible: Battery.available
        trailing: Component {
            SegmentedControl {
                width: 150; implicitHeight: 28
                model: [{key: "day", label: "24 hours"}, {key: "week", label: "7 days"}]
                current: root.week ? "week" : "day"
                onChosen: key => root.week = key === "week"
            }
        }
        Item {
            width: parent.width; height: chart.implicitHeight + 20
            BatteryChart {
                id: chart
                x: 14; y: 10; width: parent.width - 28
                span: root.week ? 7 * 86400 : 86400
                step: root.week ? 3600 : 900
                tone: root.sheetTone
            }
        }
        Repeater {
            model: [
                {title: "Health", value: Battery.health >= 0 ? Math.round(Battery.health) + "%" : "", numeric: true},
                {title: "Capacity", value: Battery.designCapacity > 0 ? Battery.capacity.toFixed(1) + " of " + Battery.designCapacity.toFixed(1) + " Wh" : "", numeric: true},
                {title: "Model", value: Battery.model, numeric: false}
            ].filter(row => row.value.length > 0)
            delegate: SettingsRow {
                id: info
                required property var modelData
                title: modelData.title
                titleColor: Theme.palette.muted
                UiText { anchors.verticalCenter: parent.verticalCenter; text: info.modelData.value; numeric: info.modelData.numeric }
            }
        }
    }

    SettingsCard {
        visible: Battery.limitAvailable
        error: Battery.limitError
        SettingsRow {
            divider: false
            symbol: "local/heart"
            ink: Battery.limitOn ? root.sheetTone : Theme.palette.text
            title: "Charge limit"
            subtitle: "Stops at " + Battery.chargeLimit + "%"
            ToggleSwitch {
                accent: root.sheetTone
                // Follows the limit the battery reports, not the click.
                checkable: false
                checked: Battery.limitOn
                Accessible.name: "Charge limit · " + (checked ? "on" : "off")
                onClicked: Battery.setLimitOn(!Battery.limitOn)
            }
        }
    }

    SettingsCard {
        title: "Performance"
        visible: Performance.available
        error: Performance.degraded
        SettingsPick {
            divider: false
            symbol: "local/plug"
            title: "Plugged in"
            choices: root.profileChoices
            current: Performance.chargerProfile
            onChosen: key => Performance.choose("chargerProfile", key)
        }
        SettingsPick {
            symbol: "local/battery-medium"
            title: "On battery"
            choices: root.profileChoices
            current: Performance.batteryProfile
            onChosen: key => Performance.choose("batteryProfile", key)
        }
        SettingsRow {
            visible: Battery.available
            symbol: "local/leaf"
            title: "Power saver when low"
            subtitle: "At " + Performance.lowAt + "% on battery"
            ToggleSwitch {
                accent: root.sheetTone
                checkable: false
                checked: Performance.saverWhenLow
                Accessible.name: "Power saver when low · " + (checked ? "on" : "off")
                onClicked: Performance.choose("saverWhenLow", !Performance.saverWhenLow)
            }
        }
    }

    SettingsCard {
        title: "When the lid closes"
        visible: Battery.available
        SettingsPick {
            divider: false
            symbol: "local/plug"
            title: "Plugged in"
            choices: PowerButtons.lidChoices
            current: PowerButtons.lidPlugged
            onChosen: key => PowerButtons.choose("lidPlugged", key)
        }
        SettingsPick {
            symbol: "local/battery-medium"
            title: "On battery"
            choices: PowerButtons.lidChoices
            current: PowerButtons.lidBattery
            onChosen: key => PowerButtons.choose("lidBattery", key)
        }
    }

    SettingsCard {
        SettingsPick {
            divider: false
            symbol: "local/power"
            title: "Power button"
            choices: PowerButtons.buttonChoices
            current: PowerButtons.button
            onChosen: key => PowerButtons.choose("button", key)
        }
    }
}
