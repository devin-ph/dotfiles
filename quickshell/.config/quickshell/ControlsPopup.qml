pragma ComponentBehavior: Bound
import QtQuick
import Quickshell

// The controls cluster's sheet: media & audio (MixerView: now playing, the mixer) or the control centre
// (NotificationCenter: notifications, do not disturb), on one glass surface.
PopupSheet {
    id: root
    tone: view === "notifications" ? Theme.palette.toneNotifications : Theme.palette.toneAudio
    property string view: "audio"
    // Which bar control opened the media & audio view: "media" (now playing) or "audio".
    property string source: "audio"
    readonly property bool notificationsShown: visible && view === "notifications"
    title: view === "notifications" ? "Notifications" : "Media & audio"
    sheetBody: view === "notifications" ? notificationsView : audioView
    headerActions: view === "notifications" && Notifications.count > 0 ? clearAll : null
    function open(kind: string): void {
        const next = kind === "notifications" ? "notifications" : "audio";
        const from = kind === "media" ? "media" : "audio";
        if (visible && view === next && (next === "notifications" || source === from)) { visible = false; return; }
        const switching = visible && view !== next;
        if (next === "audio" && !(visible && view === "audio")) deck.reset();
        view = next;
        source = from;
        if (switching) reenter(); else visible = true;
        Qt.callLater(() => root.focusContent());
    }
    // The media deck outlives the sheet's body, which is built afresh at each opening: built once,
    // it keeps its artwork and player, and the media & audio view borrows it while it shows.
    Item {
        id: deckHome
        visible: false
        MediaDeck { id: deck; keyScope: root.keyScope }
    }
    Component {
        id: audioView
        MixerView {
            keyScope: root.keyScope
            deck: deck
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
