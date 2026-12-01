import QtQuick
import Quickshell.Services.UPower

// The battery in the control centre: the charge and the time left over a tint as wide as the
// charge. It opens the Battery panel.
FocusScope {
    id: root
    signal chosen()
    // The sheet's key scope: Escape and Tab reach the sheet from any control in here.
    property Item keyScope: null
    Keys.forwardTo: keyScope ? [keyScope] : []
    readonly property bool charging: Battery.state === UPowerDeviceState.Charging
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Battery · " + Battery.value + " · " + Battery.estimate
    Accessible.onPressAction: chosen()
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { chosen(); event.accepted = true; }
    }
    Spring { id: level; epsilon: .05 }
    readonly property real percent: Battery.percent
    onPercentChanged: level.to(percent, Theme.springs.panel)
    Component.onCompleted: level.jump(percent)
    Rectangle {
        anchors.fill: parent
        radius: Theme.cardRadius
        color: Theme.palette.card
        border.width: 1
        border.color: Theme.fade(Theme.palette.text, .05)
    }
    Item {
        width: parent.width * Math.max(0, Math.min(100, level.value)) / 100
        height: parent.height
        clip: true
        Rectangle {
            width: root.width; height: root.height
            radius: Theme.cardRadius
            color: root.charging ? Theme.fade(Theme.palette.toneBattery, .24) : Theme.fade(Battery.tone, Battery.low ? .20 : .16)
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionPopup } }
        }
    }
    // Laid out like the tiles beside it: the glyph at the top, the charge and the time left below.
    BatteryGlyph {
        x: 14; y: 14; width: 20; height: 20
        charging: root.charging
        ink: Battery.tone
    }
    Column {
        x: 12; y: parent.height - 10 - height
        width: parent.width - 24
        spacing: 0
        RollingNumber {
            text: Battery.value
            face: "display"; pixelSize: 22; strong: true
            color: Theme.palette.bright
        }
        UiText {
            width: parent.width
            text: Battery.estimate; role: "supporting"; elide: Text.ElideRight
            color: Battery.low ? Battery.ink : Theme.palette.muted
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: Theme.cardRadius
        color: Theme.fade(Theme.palette.text, pointer.containsMouse ? Theme.hoverAlpha : 0)
        border.width: root.activeFocus && root.focusReason !== Qt.MouseFocusReason ? Theme.focusWidth : 0
        border.color: Theme.palette.focus
        Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
    }
    MouseArea {
        id: pointer
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.chosen()
    }
}
