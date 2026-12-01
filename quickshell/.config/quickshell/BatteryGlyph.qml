import QtQuick
import QtQuick.Effects
import QtQuick.Shapes

// The battery drawn in a 26 × 14 box: its outline with a fill as wide as the charge, and a small
// badge at the lower right corner (Battery.mark) with a clear halo cut around it, so the fill is
// never covered. While it charges, the fill rises to where charging stops (Battery.target), holds a
// beat, glides back to the charge and rests; it never fades or empties.
Item {
    id: root
    property color ink: Theme.palette.toneBattery
    readonly property real level: Math.max(.06, Math.min(1, Battery.percent / 100))
    readonly property real target: Math.max(level, Battery.target / 100)
    readonly property string mark: Battery.mark
    readonly property bool charging: mark === "charging"
    readonly property real unit: width / 26
    readonly property var marks: ({
        charging: "M23.1 6.2L19.4 10.6H21.7L20.9 13.8L24.6 9.4H22.3L23.1 6.2Z",
        held: "M22 13.2C18.9 11.2 18.4 8.9 19.4 7.7C20.3 6.6 21.5 6.9 22 7.9C22.5 6.9 23.7 6.6 24.6 7.7C25.6 8.9 25.1 11.2 22 13.2Z",
        full: "M20.4 6.4h1.1v1.6h1v-1.6h1.1v1.6h1v1.9a2.6 2.6 0 0 1-2 2.3v1.5h-1.2v-1.5a2.6 2.6 0 0 1-2-2.3V8h1Z"
    })
    readonly property string path: marks[mark] || ""
    implicitWidth: 22; implicitHeight: Math.round(implicitWidth * 14 / 26)
    property real sweep: level
    onLevelChanged: if (!charge.running) sweep = level
    onChargingChanged: restart()
    onTargetChanged: restart()
    Component.onCompleted: restart()
    // Nothing to sweep once the charge has reached where charging stops.
    function restart(): void { charge.stop(); sweep = level; if (charging && visible && target > level + .01) charge.start(); }
    onVisibleChanged: restart()
    SequentialAnimation {
        id: charge
        loops: Animation.Infinite
        NumberAnimation { target: root; property: "sweep"; to: root.target; duration: 1280; easing.type: Easing.InOutSine }
        PauseAnimation { duration: 384 }
        NumberAnimation { target: root; property: "sweep"; to: root.level; duration: 1088; easing.type: Easing.InOutSine }
        PauseAnimation { duration: 448 }
    }
    // The body, with the badge's halo cut out of it.
    Item {
        id: body
        width: 26 * root.unit; height: 14 * root.unit
        layer.enabled: root.path.length > 0
        layer.samples: 4
        layer.effect: MultiEffect {
            maskEnabled: true
            maskInverted: true
            maskSource: halo
            maskThresholdMin: .5
            maskSpreadAtMin: 1
        }
        Rectangle {
            x: .25 * root.unit; y: .85 * root.unit
            width: 20.5 * root.unit; height: 10.3 * root.unit
            radius: 3.35 * root.unit
            color: "transparent"
            border.width: 1.5 * root.unit
            border.color: root.ink
        }
        Rectangle {
            x: 21 * root.unit; y: 4.3 * root.unit
            width: 1.8 * root.unit; height: 3.4 * root.unit
            radius: .9 * root.unit
            color: root.ink
        }
        Rectangle {
            x: 2.8 * root.unit; y: 3.4 * root.unit
            width: 15.4 * root.unit * root.sweep; height: 5.2 * root.unit
            radius: 1.3 * root.unit
            color: root.ink
        }
    }
    Item {
        id: halo
        width: body.width; height: body.height
        visible: false
        layer.enabled: true
        Shape {
            width: 26; height: 14
            scale: root.unit; transformOrigin: Item.TopLeft
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                fillColor: "black"; strokeColor: "black"; strokeWidth: 2.8
                joinStyle: ShapePath.RoundJoin
                PathSvg { path: root.path }
            }
        }
    }
    Shape {
        visible: root.path.length > 0
        width: 26; height: 14
        scale: root.unit; transformOrigin: Item.TopLeft
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            fillColor: root.ink; strokeWidth: -1
            PathSvg { path: root.path }
        }
    }
}
