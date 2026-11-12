pragma ComponentBehavior: Bound
import QtQuick
import Quickshell

// The controls cluster's sheet: media & audio (MixerView, ticket 12: now playing, the mixer) or the control centre
// (NotificationCenter, ticket 13: notifications, do not disturb), on one glass surface.
PopupSheet {
    id: root
    tone: view === "notifications" ? Theme.palette.toneNotifications : Theme.palette.toneAudio
    property string view: "audio"
    // Which bar control opened the media & audio view: "media" (now playing) or "audio".
    property string source: "audio"
    property int openSerial: 0
    onOpened: openSerial++
    readonly property bool notificationsShown: visible && view === "notifications"
    title: view === "notifications" ? "Notifications" : "Media & audio"
    surfaceWidth: view === "notifications" ? 376 : 392
    sheetBody: view === "notifications" ? notificationsView : audioView
    headerActions: view === "notifications" && Notifications.count > 0 ? clearAll : null
    function open(kind: string): void {
        const next = kind === "notifications" ? "notifications" : "audio";
        const from = kind === "media" ? "media" : "audio";
        if (visible && view === next && (next === "notifications" || source === from)) { visible = false; return; }
        view = next;
        source = from;
        visible = true;
        Qt.callLater(() => root.focusContent());
    }
    Component {
        id: audioView
        MixerView {
            keyScope: root.keyScope
            openSerial: root.openSerial
            onSettingsRequested: { root.visible = false; Quickshell.execDetached(["/usr/bin/pavucontrol"]); }
        }
    }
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
    Component {
        id: notificationsView
        NotificationCenter {
            keyScope: root.keyScope
            onActivated: root.visible = false
        }
    }
}
