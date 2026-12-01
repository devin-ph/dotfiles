import QtQuick

// The battery drawn as its outline with a fill as wide as the charge. While it charges the fill
// sweeps up to full, fades, and starts again from the charge.
Item {
    id: root
    // 0..1
    property real level: Battery.percent / 100
    property bool charging: false
    property color ink: Theme.palette.toneBattery
    readonly property real unit: width / 24
    readonly property real fill: Math.max(.08, Math.min(1, level))
    property real sweep: fill
    implicitWidth: Theme.iconSize; implicitHeight: Theme.iconSize
    onFillChanged: if (!charge.running) sweep = fill
    onChargingChanged: { charge.stop(); sweep = fill; bar.opacity = 1; if (charging) charge.start(); }
    Component.onCompleted: if (charging) charge.start()
    Rectangle {
        x: 1.9 * root.unit; y: 6.4 * root.unit
        width: 18.2 * root.unit; height: 11.2 * root.unit
        radius: 3 * root.unit
        color: "transparent"
        border.width: (root.width <= 18 ? 2 : 1.6) * root.unit
        border.color: root.ink
    }
    Rectangle {
        x: 21.1 * root.unit; y: 9.7 * root.unit
        width: 1.7 * root.unit; height: 4.6 * root.unit
        radius: .85 * root.unit
        color: root.ink
    }
    Rectangle {
        id: bar
        x: 4.3 * root.unit; y: 8.8 * root.unit
        width: 13.4 * root.unit * root.sweep; height: 6.4 * root.unit
        radius: 1.3 * root.unit
        color: root.ink
    }
    SequentialAnimation {
        id: charge
        loops: Animation.Infinite
        NumberAnimation { target: root; property: "sweep"; to: 1; duration: 1540; easing.type: Easing.InOutSine }
        NumberAnimation { target: bar; property: "opacity"; to: .25; duration: 440; easing.type: Easing.InOutSine }
        ScriptAction { script: root.sweep = root.fill }
        NumberAnimation { target: bar; property: "opacity"; to: 1; duration: 220; easing.type: Easing.OutCubic }
    }
}
