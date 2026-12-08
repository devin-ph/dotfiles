import QtQuick

// Living Centrepiece clock (DESIGN.md §6.1): crisp upright HH:mm (gently breathing colon)
// paired with a short locale date ("Tue 8") in Be Vietnam Pro. Clicking toggles the Calendar
// sheet; while open, seconds appear and the pill takes a soft mineral accent wash.
Item {
    id: root
    required property date now
    property bool expanded: false
    signal clicked()
    // The separators breathe calmly with the seconds.
    readonly property real beat: now.getSeconds() % 2 ? .50 : 1
    readonly property string shortDate: now.toLocaleDateString(Qt.locale(), "ddd d")
    width: control.width
    height: Theme.barHeight

    Item {
        id: control
        anchors.centerIn: parent
        width: row.width + 20
        height: 30
        Spring { id: press; value: 1; target: 1; epsilon: .0005 }
        scale: press.value

        Rectangle {
            anchors.fill: parent
            radius: height / 2
            color: root.expanded ? Theme.fade(Theme.palette.primary, Theme.selectedAlpha)
                : Theme.fade(Theme.palette.text, mouse.pressed ? Theme.pressedAlpha : mouse.containsMouse ? Theme.hoverAlpha : 0)
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
        }

        Row {
            id: row
            anchors.centerIn: parent
            spacing: 0

            UiText {
                text: Qt.formatDateTime(root.now, "HH")
                role: "clock"
                color: Theme.palette.bright
                anchors.verticalCenter: parent.verticalCenter
            }
            UiText {
                text: ":"
                role: "clock"
                color: root.expanded ? Theme.palette.primary : Theme.fade(Theme.palette.text, .68)
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: -1
                leftPadding: 1; rightPadding: 1
                opacity: root.beat
                Behavior on opacity { NumberAnimation { duration: 450; easing.type: Easing.InOutSine } }
            }
            UiText {
                text: Qt.formatDateTime(root.now, "mm")
                role: "clock"
                color: Theme.palette.bright
                anchors.verticalCenter: parent.verticalCenter
            }
            UiText {
                visible: root.expanded
                text: ":"
                role: "clock"
                color: Theme.palette.primary
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: -1
                leftPadding: 1; rightPadding: 1
                opacity: root.beat
                Behavior on opacity { NumberAnimation { duration: 450; easing.type: Easing.InOutSine } }
            }
            UiText {
                visible: root.expanded
                text: Qt.formatDateTime(root.now, "ss")
                role: "clock"
                color: Theme.palette.bright
                anchors.verticalCenter: parent.verticalCenter
            }
            UiText {
                text: "·"
                role: "body"
                color: Theme.fade(Theme.palette.muted, .75)
                leftPadding: 7; rightPadding: 7
                anchors.verticalCenter: parent.verticalCenter
            }
            UiText {
                text: root.shortDate
                role: "body"
                color: root.expanded ? Theme.palette.text : Theme.palette.muted
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: press.to(.975, Theme.springs.press)
        onReleased: press.to(1, Theme.springs.press)
        onCanceled: press.to(1, Theme.springs.press)
        onClicked: root.clicked()
    }

    Hint {
        owner: root
        requested: mouse.containsMouse && !root.expanded
        text: root.now.toLocaleDateString(Qt.locale(), Locale.LongFormat)
    }

    Accessible.role: Accessible.Button
    Accessible.name: "Calendar · " + now.toLocaleDateString(Qt.locale(), Locale.LongFormat) + " " + Qt.formatTime(now, "HH:mm:ss")
    Accessible.onPressAction: clicked()
}
