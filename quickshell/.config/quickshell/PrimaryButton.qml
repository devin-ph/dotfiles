import QtQuick
import QtQuick.Controls

// The main action of a surface: solid primary with on-accent content (the annotator's Copy).
Button {
    id: primary
    property string symbol: ""
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    implicitHeight: Theme.controlHeight
    implicitWidth: primaryRow.implicitWidth + 28
    opacity: enabled ? 1 : Theme.disabledOpacity
    background: Rectangle {
        radius: Theme.controlRadius
        color: primary.down ? Theme.mix(Theme.palette.primary, "black", .15)
            : primary.hovered ? Theme.mix(Theme.palette.primary, "white", .1) : Theme.palette.primary
        Behavior on color { ColorAnimation { duration: Theme.motionFast } }
    }
    contentItem: Item {
        Row {
            id: primaryRow
            anchors.centerIn: parent
            spacing: 7
            SymbolIcon {
                anchors.verticalCenter: parent.verticalCenter
                visible: primary.symbol.length > 0
                width: Theme.iconSize; height: Theme.iconSize
                name: primary.symbol; ink: Theme.palette.onAccent
            }
            UiText {
                anchors.verticalCenter: parent.verticalCenter
                text: primary.text; role: "body"; strong: true
                color: Theme.palette.onAccent
            }
        }
    }
}
