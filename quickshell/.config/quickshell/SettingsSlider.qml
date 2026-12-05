import QtQuick

// A row on a Settings page whose value is a level: the bar at its end (LevelSlider: a tap sets
// it, the arrow keys and, once it has been clicked or tabbed into, the wheel step it), with the
// figure inside (`figureFor`: 600 ms, 25/s).
SettingsRow {
    id: root
    property real value: 0
    property alias from: bar.from
    property alias to: bar.to
    property alias stepSize: bar.stepSize
    property alias figureFor: bar.figureFor
    property alias keyScope: bar.keyScope
    signal moved(real value)
    LevelSlider {
        id: bar
        anchors.verticalCenter: parent.verticalCenter
        width: Math.min(300, root.width * .5); height: 30
        level: root.value
        wheelOnFocus: true
        Accessible.name: root.title + " · " + bar.figure
        onMoved: value => root.moved(value)
    }
}
