pragma ComponentBehavior: Bound
import QtQuick

// The notification centre, opened from the bell: the notification history as one stack per
// app, and do not disturb (NotificationCenter); Clear all in its heading.
PopupSheet {
    id: root
    title: "Notifications"
    tone: Theme.palette.toneNotifications
    headerActions: Notifications.count > 0 ? clearAll : null
    Component {
        id: clearAll
        ControlButton {
            Keys.forwardTo: [root.keyScope]
            implicitHeight: 26; padding: 4
            text: "Clear all"; textRole: "supporting"
            accent: root.tone
            Accessible.name: "Clear all notifications"
            onClicked: Notifications.clear("")
        }
    }
    sheetBody: NotificationCenter {
        keyScope: root.keyScope
        onActivated: root.dismiss()
    }
}
