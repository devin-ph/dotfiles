import QtQuick
import Quickshell.Services.UPower
import Quickshell.Widgets

// Full-width rich tactile battery card in the control centre:
// Top row shows BatteryGlyph + bold percentage + compact state pill on the left, live remaining
// time & wattage + chevron drill-down cue on the right; bottom row spans a recessed tactile
// ceramic charge gauge with an 80% notch tick when charge limit is active. Zero hover Hints.
FocusScope {
    id: root
    signal chosen()
    // The sheet's key scope: Escape and Tab reach the sheet from any control in here.
    property Item keyScope: null
    Keys.forwardTo: keyScope ? [keyScope] : []

    readonly property bool charging: Battery.state === UPowerDeviceState.Charging
    readonly property bool discharging: Battery.state === UPowerDeviceState.Discharging
    readonly property bool accentedState: charging || Battery.held || Battery.low
    readonly property string stateLabel: charging ? "Charging"
        : Battery.held ? "Held " + Battery.heldAt + "%"
        : Battery.mark === "full" ? "Full"
        : "On battery"
    readonly property real limitRatio: Math.max(.1, Math.min(.98, (Battery.limit > 0 ? Battery.limit : Battery.chargeLimit) / 100))

    implicitHeight: 74
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: "Battery · " + Battery.value + " · " + stateLabel
    Accessible.onPressAction: chosen()
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { chosen(); event.accepted = true; }
    }

    Spring { id: press; value: 1; target: 1; epsilon: .0005 }
    scale: press.value
    Spring { id: level; epsilon: .05 }
    readonly property real percent: Battery.percent
    onPercentChanged: level.to(percent, Theme.springs.glide)
    Component.onCompleted: level.jump(percent)

    // Base tonal card surface.
    Rectangle {
        anchors.fill: parent
        radius: Theme.cardRadius
        color: Theme.palette.card
        border.width: root.activeFocus && root.focusReason !== Qt.MouseFocusReason ? Theme.focusWidth : 0
        border.color: Theme.palette.focus
    }
    // Calm neutral hover wash.
    Rectangle {
        anchors.fill: parent
        radius: Theme.cardRadius
        color: Theme.fade(Theme.palette.text, pointer.containsMouse ? Theme.hoverAlpha : 0)
        Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
    }

    // Top row: glyph + bold % + state pill on left; time & wattage + chevron on right.
    Item {
        x: 14; y: 12
        width: Math.max(0, parent.width - 28)
        height: 26
        Row {
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            spacing: 8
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
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                height: 20
                width: stateText.implicitWidth + 14
                radius: height / 2
                color: root.accentedState
                    ? Theme.fade(Battery.tone, Theme.isLight ? .14 : .18)
                    : Theme.fade(Theme.palette.text, .07)
                Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionPopup } }
                UiText {
                    id: stateText
                    anchors.centerIn: parent
                    text: root.stateLabel
                    role: "caption"; strong: true
                    color: root.accentedState ? Battery.tone : Theme.palette.muted
                }
            }
        }
        SymbolIcon {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: 12; height: 12
            name: "local/caret-right"
            ink: pointer.containsMouse ? Theme.palette.text : Theme.palette.muted
            transform: Translate {
                x: pointer.containsMouse ? 2 : 0
                Behavior on x { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveGlass } }
            }
        }
    }

    // Bottom row: full-width recessed tactile ceramic charge gauge + delicate 80% notch tick.
    Item {
        id: gauge
        x: 14; y: parent.height - 14 - height
        width: Math.max(0, parent.width - 28)
        height: 8
        ClippingRectangle {
            anchors.fill: parent
            radius: height / 2
            color: Theme.isLight ? Theme.fade(Theme.palette.text, .10) : Theme.fade(Theme.palette.shadow, .48)
            border.width: 1
            border.color: Theme.fade(Theme.palette.text, Theme.isLight ? .08 : .10)
            Rectangle {
                anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                height: 3
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Theme.fade(Theme.palette.shadow, Theme.isLight ? .14 : .40) }
                    GradientStop { position: 1.0; color: "transparent" }
                }
            }
            Rectangle {
                anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
                height: 1
                color: Theme.fade(Theme.isLight ? "#ffffff" : Theme.palette.bright, Theme.isLight ? .42 : .06)
            }
            Rectangle {
                x: 1; y: 1
                width: Math.max(0, (parent.width - 2) * Math.max(0, Math.min(100, level.value)) / 100)
                height: parent.height - 2
                radius: height / 2
                color: Battery.tone
                Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionPopup } }
            }
        }
        // Delicate vertical charge-limit notch tick when charge limit is active.
        Rectangle {
            visible: Battery.limitOn
            x: Math.round(gauge.width * root.limitRatio) - 1
            anchors.verticalCenter: parent.verticalCenter
            width: 2; height: 12; radius: 1
            color: Theme.palette.bright
            Rectangle {
                z: -1
                anchors.centerIn: parent
                width: parent.width + 2; height: parent.height + 2
                radius: 2
                color: Theme.fade(Theme.palette.shadow, Theme.isLight ? .28 : .60)
            }
        }
    }

    MouseArea {
        id: pointer
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: press.to(.975, Theme.springs.press)
        onReleased: press.to(1, Theme.springs.press)
        onCanceled: press.to(1, Theme.springs.press)
        onClicked: root.chosen()
    }
}
