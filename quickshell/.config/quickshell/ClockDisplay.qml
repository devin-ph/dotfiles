import QtQuick
import QtQuick.Controls

Item {
    id: root
    required property date now
    property bool expanded: false
    signal clicked()
    width: 76; height: Theme.barHeight
    Rectangle {
        anchors.fill: parent
        anchors.leftMargin: 3; anchors.rightMargin: 3
        anchors.topMargin: (root.height - Theme.barControlHeight) / 2
        anchors.bottomMargin: (root.height - Theme.barControlHeight) / 2
        radius: Theme.controlRadius
        color: root.expanded ? Theme.fade(Theme.palette.toneCalendar, Theme.selectedAlpha) : Theme.fade(Theme.palette.text, mouse.containsMouse ? Theme.hoverAlpha : 0)
        Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
    }
    Row {
        anchors.centerIn: parent
        UiText { text: Qt.formatDateTime(root.now, "HH"); role: "clock"; color: Theme.palette.bright; anchors.verticalCenter: parent.verticalCenter }
        // The separator carries the calendar's tone and breathes with the seconds.
        UiText {
            text: ":"; role: "clock"; color: Theme.palette.toneCalendar
            anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: -1
            leftPadding: 1; rightPadding: 1
            opacity: root.now.getSeconds() % 2 ? .55 : 1
            Behavior on opacity { NumberAnimation { duration: 400; easing.type: Easing.InOutSine } }
        }
        UiText { text: Qt.formatDateTime(root.now, "mm"); role: "clock"; color: Theme.palette.bright; anchors.verticalCenter: parent.verticalCenter }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: root.clicked()
    }
    Hint { owner: root; requested: mouse.containsMouse && !root.expanded; text: root.now.toLocaleDateString(Qt.locale(), Locale.LongFormat) }
    Accessible.role: Accessible.Button
    Accessible.name: "Calendar · " + now.toLocaleDateString(Qt.locale(), Locale.LongFormat) + " " + Qt.formatTime(now, "HH:mm:ss")
    Accessible.onPressAction: clicked()
}
