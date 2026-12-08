import QtQuick
import QtQuick.Controls

// The main action of a surface: solid primary fill with guaranteed >= 4.5:1 onAccent content
// and tactile ceramic depress along Theme.springs.press (DESIGN.md §4.1).
Button {
    id: primary
    property string symbol: ""
    hoverEnabled: true
    focusPolicy: Qt.TabFocus
    implicitHeight: Theme.controlHeight
    implicitWidth: primaryRow.implicitWidth + 28
    opacity: enabled ? 1 : Theme.disabledOpacity
    Spring { id: press; value: 1; target: 1; epsilon: .0005 }
    scale: press.value
    onPressedChanged: press.to(pressed ? .975 : 1, Theme.springs.press)
    background: Rectangle {
        radius: Theme.controlRadius
        color: primary.down ? Theme.mix(Theme.palette.primary, Theme.isLight ? "black" : "white", .16)
            : primary.hovered ? Theme.mix(Theme.palette.primary, Theme.isLight ? "black" : "white", .08) : Theme.palette.primary
        border.width: primary.visualFocus ? Theme.focusWidth : 0
        border.color: Theme.palette.focus
        Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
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
