import QtQuick
import Quickshell.Services.UPower

// The battery on the control centre's main page: the charge beside its glyph, then its state with
// the time and the power it draws or takes ("2 h 32 min left · 18.2 W", "Held at 80%"), over a tint
// as wide as the charge. It opens the Battery panel.
FocusScope {
    id: root
    signal chosen()
    // The sheet's key scope: Escape and Tab reach the sheet from any control in here.
    property Item keyScope: null
    Keys.forwardTo: keyScope ? [keyScope] : []
    readonly property bool charging: Battery.state === UPowerDeviceState.Charging
    readonly property bool moving: charging || Battery.state === UPowerDeviceState.Discharging
    readonly property string line: Battery.estimate + (moving && Battery.power > 0 ? " · " + Battery.power.toFixed(1) + " W" : "")
    implicitHeight: 72
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Battery · " + Battery.value + " · " + line
    Accessible.onPressAction: chosen()
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { chosen(); event.accepted = true; }
    }
    Spring { id: press; value: 1; target: 1; epsilon: .0005 }
    scale: press.value
    Spring { id: level; epsilon: .05 }
    readonly property real percent: Battery.percent
    onPercentChanged: level.to(percent, Theme.springs.move)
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
            color: Theme.fade(Battery.tone, .14)
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionPopup } }
        }
    }
    Row {
        x: 12; y: 12
        spacing: 9
        BatteryGlyph {
            anchors.verticalCenter: parent.verticalCenter
            width: 26; height: 14
            ink: Battery.tone
        }
        UiText {
            anchors.verticalCenter: parent.verticalCenter
            text: Battery.value
            face: "display"; font.pixelSize: 20; strong: true
            color: Theme.palette.bright
        }
    }
    UiText {
        x: 12; y: parent.height - 11 - height
        width: parent.width - 24
        text: root.line; role: "supporting"; elide: Text.ElideRight
        color: Battery.low ? Theme.palette.warning : Theme.palette.muted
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
        onPressed: press.to(.96, Theme.springs.press)
        onReleased: press.to(1, Theme.springs.press)
        onCanceled: press.to(1, Theme.springs.press)
        onClicked: root.chosen()
    }
}
