import QtQuick

// A colour to pick for the annotator's brush; ringed while it is the brush colour.
Item {
    id: swatch
    property string value
    property int size: 20
    readonly property bool current: Qt.colorEqual(Annotator.brushColor, value)
    anchors.verticalCenter: parent ? parent.verticalCenter : undefined
    width: size + 8; height: size + 8
    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: "transparent"
        border.width: swatch.current ? 2 : 0
        border.color: Theme.palette.bright
    }
    Rectangle {
        anchors.centerIn: parent
        width: swatch.size; height: width; radius: width / 2
        color: swatch.value
        border.width: 1
        border.color: Theme.fade(Theme.palette.text, .22)
        scale: swatchMouse.containsMouse && !swatch.current ? 1.12 : 1
        Behavior on scale { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
    }
    MouseArea {
        id: swatchMouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: { Annotator.setBrush({color: swatch.value}); if (Annotator.tool === "pick") Annotator.tool = "brush"; }
    }
}
