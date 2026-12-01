pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// The control centre's Display panel, opened from the moon beside the brightness: the brightness,
// night light, and its one schedule, sunset to sunrise (NightLight).
Column {
    id: root
    property Item keyScope: null
    readonly property color tone: Theme.palette.toneBattery
    readonly property color sheetTone: tone
    spacing: 10
    Component.onCompleted: NightLight.refresh()
    LevelSlider {
        width: parent.width; height: 36
        visible: Brightness.device !== ""
        keyScope: root.keyScope
        figureLeads: true
        tone: root.tone
        from: 1
        available: Brightness.available
        level: Brightness.percent; context: Brightness.device
        symbolFor: value => value < 50 ? "local/sun-dim" : "local/sun"
        Accessible.name: "Brightness · " + Brightness.value
        onMoved: (value, target) => { if (target === Brightness.device) Brightness.setPercent(value); }
    }
    // Night light: a larger disc, solid in the tone while it is on, and what it is doing.
    Item {
        width: parent.width; height: 60
        visible: NightLight.available
        Rectangle {
            anchors.fill: parent
            radius: Theme.cardRadius
            color: Theme.palette.card
            border.width: 1
            border.color: Theme.fade(Theme.palette.text, .05)
        }
        RowLayout {
            x: 10; width: parent.width - 20; height: parent.height
            spacing: 10
            Rectangle {
                Layout.preferredWidth: 36; Layout.preferredHeight: 36
                radius: 18
                color: NightLight.on ? root.tone : Theme.fade(Theme.palette.text, .08)
                Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionPopup } }
                SymbolIcon {
                    anchors.centerIn: parent; width: 18; height: 18
                    name: "local/moon"; filled: NightLight.on
                    ink: NightLight.on ? Theme.palette.onAccent : Theme.palette.text
                }
            }
            ColumnLayout {
                Layout.fillWidth: true; Layout.minimumWidth: 0
                spacing: 0
                UiText { Layout.fillWidth: true; text: "Night light"; role: "title"; color: Theme.palette.bright; elide: Text.ElideRight }
                UiText { Layout.fillWidth: true; text: NightLight.detail; role: "supporting"; elide: Text.ElideRight }
            }
            ToggleSwitch {
                Keys.forwardTo: root.keyScope ? [root.keyScope] : []
                accent: root.tone
                // Follows night light, which the schedule also moves.
                checkable: false
                checked: NightLight.on
                Accessible.name: "Night light · " + (NightLight.on ? "on" : "off")
                onClicked: NightLight.toggle()
            }
        }
    }
    Card {
        width: parent.width
        padding: 10
        visible: NightLight.available && NightLight.scheduleAvailable
        symbol: "local/sun-horizon"
        title: "Sunset to sunrise"
        subtitle: NightLight.hours
        tone: NightLight.schedule ? root.tone : Theme.palette.text; filled: NightLight.schedule
        trailing: Component {
            ToggleSwitch {
                Keys.forwardTo: root.keyScope ? [root.keyScope] : []
                accent: root.tone
                checkable: false
                checked: NightLight.schedule
                Accessible.name: "Sunset to sunrise · " + (NightLight.schedule ? "on" : "off")
                onClicked: NightLight.setSchedule(!NightLight.schedule)
            }
        }
    }
}
