import QtQuick
import QtQuick.Controls

// The centre island's clock: hours and minutes, and the seconds too while the calendar is open (a
// click opens it); the separators carry the calendar's tone and breathe with the seconds. Tinted in
// that tone while the calendar is open.
Item {
    id: root
    required property date now
    property bool expanded: false
    signal clicked()
    // The separators breathe with the seconds.
    readonly property real beat: now.getSeconds() % 2 ? .55 : 1
    width: control.width + Theme.islandPad * 2; height: Theme.barHeight
    Item {
        id: control
        anchors.centerIn: parent
        width: row.width + 26; height: Theme.barControlHeight
        Spring { id: press; value: 1; target: 1; epsilon: .0005 }
        scale: press.value
        Rectangle {
            anchors.fill: parent
            radius: Theme.controlRadius
            color: root.expanded ? Theme.fade(Theme.palette.toneCalendar, Theme.selectedAlpha) : Theme.fade(Theme.palette.text, mouse.pressed ? Theme.pressedAlpha : mouse.containsMouse ? Theme.hoverAlpha : 0)
            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
        }
        Row {
            id: row
            anchors.centerIn: parent
            UiText { text: Qt.formatDateTime(root.now, "HH"); role: "clock"; color: Theme.palette.bright; anchors.verticalCenter: parent.verticalCenter }
            UiText {
                text: ":"; role: "clock"; color: Theme.palette.toneCalendar
                anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: -1
                leftPadding: 1; rightPadding: 1
                opacity: root.beat
                Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.InOutSine } }
            }
            UiText { text: Qt.formatDateTime(root.now, "mm"); role: "clock"; color: Theme.palette.bright; anchors.verticalCenter: parent.verticalCenter }
            UiText {
                visible: root.expanded
                text: ":"; role: "clock"; color: Theme.palette.toneCalendar
                anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: -1
                leftPadding: 1; rightPadding: 1
                opacity: root.beat
                Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.InOutSine } }
            }
            UiText { visible: root.expanded; text: Qt.formatDateTime(root.now, "ss"); role: "clock"; color: Theme.palette.bright; anchors.verticalCenter: parent.verticalCenter }
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onPressed: press.to(.96, Theme.springs.press)
        onReleased: press.to(1, Theme.springs.press)
        onCanceled: press.to(1, Theme.springs.press)
        onClicked: root.clicked()
    }
    Hint { owner: root; requested: mouse.containsMouse && !root.expanded; text: root.now.toLocaleDateString(Qt.locale(), Locale.LongFormat) }
    Accessible.role: Accessible.Button
    Accessible.name: "Calendar · " + now.toLocaleDateString(Qt.locale(), Locale.LongFormat) + " " + Qt.formatTime(now, "HH:mm:ss")
    Accessible.onPressAction: clicked()
}
