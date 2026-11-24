import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower

Item {
    id: root
    property string activeView: ""
    signal requested(string view)
    function centerFor(view: string): real {
        const button = view === "notifications" ? notificationsButton : view === "media" ? mediaButton : view === "audio" ? audioButton
            : view === "connectivity" ? connectivityButton : view === "power" ? powerButton : batteryButton;
        return button.mapToItem(root, button.width / 2, 0).x;
    }
    readonly property real mediaWidth: mediaButton.visible ? mediaButton.width : 0
    readonly property real mediaOffset: mediaButton.offset
    // Now playing and audio open the same media & audio sheet, so they light up as one.
    readonly property bool mediaAudioActive: activeView === "media" || activeView === "audio"
    readonly property bool mediaAudioHovered: mediaButton.hovered || audioButton.hovered
    readonly property bool mediaAudioDown: mediaButton.down || audioButton.down
    implicitWidth: row.implicitWidth
    height: Theme.barHeight
    // One highlight spans now playing, the gap between them and audio, so the pair reads as a single control.
    Rectangle {
        id: mediaAudioHighlight
        readonly property real start: row.x + (mediaButton.visible ? mediaButton.x : audioButton.x)
        x: start
        y: row.y + audioButton.y
        width: row.x + audioButton.x + audioButton.width - start
        height: audioButton.height
        radius: Theme.controlRadius
        color: root.mediaAudioActive ? Theme.fade(Theme.palette.toneAudio, Theme.selectedAlpha + (root.mediaAudioDown ? .06 : 0))
            : Theme.fade(Theme.palette.text, root.mediaAudioDown ? Theme.pressedAlpha : root.mediaAudioHovered ? Theme.hoverAlpha : 0)
        Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
    }
    RowLayout {
        id: row
        anchors.centerIn: parent
        height: Theme.barHeight; spacing: Theme.barGap
        RecordingButton { visible: Recorder.recording }
        ControlButton {
            id: notificationsButton
            accent: Theme.palette.toneNotifications
            compact: true
            symbol: Notifications.dnd ? "status/notifications-disabled" : "legacy/preferences-system-notifications"
            selected: root.activeView === "notifications"
            ink: Notifications.count > 0 || Notifications.dnd ? Theme.palette.toneNotifications : Theme.palette.muted
            // The count: the badge only says some exist.
            hint: Notifications.count === 0 ? "" : Notifications.count === 1 ? "1 notification" : Notifications.count + " notifications"
            Accessible.name: "Notifications · " + Notifications.count + (Notifications.dnd ? " · Do not disturb" : "")
            onClicked: root.requested("notifications")
            // Unread badge: a small dot that pops in with the first notification.
            Rectangle {
                width: 6; height: 6; radius: 3
                x: parent.width - 10; y: 7
                color: Notifications.dnd ? Theme.palette.muted : Theme.palette.highlight
                border.width: 1; border.color: Theme.palette.bar
                scale: Notifications.count > 0 ? 1 : 0
                visible: scale > 0
                Behavior on scale { NumberAnimation { duration: Theme.motionPopup; easing.type: Easing.OutQuint } }
            }
            MouseArea {
                anchors.fill: parent; acceptedButtons: Qt.RightButton
                onClicked: Notifications.setDnd(!Notifications.dnd)
            }
        }
        MediaButton {
            id: mediaButton
            selected: root.mediaAudioActive
            joined: true
            onClicked: root.requested("media")
        }
        ControlButton {
            id: audioButton
            accent: Theme.palette.toneAudio
            compact: true
            readonly property var sink: Mixer.defaultSink
            symbol: Mixer.outputIcon
            selected: root.mediaAudioActive
            joined: true
            ink: Mixer.muted(sink) ? Theme.palette.muted : Theme.palette.toneAudio
            // Where the sound plays and the microphone listens, with their levels (grey while muted).
            hint: Mixer.available(sink) ? "" : "Audio unavailable"
            hintRows: !Mixer.available(sink) ? [] : [sink, Mixer.defaultSource].filter(n => Mixer.available(n))
                .map(n => ({label: Mixer.place(n), value: Mixer.volume(n) + "%", muted: Mixer.muted(n)}))
            onHoveredChanged: if (hovered) Mixer.readPorts()
            Accessible.name: "Audio · " + Mixer.reading(sink)
            onClicked: root.requested("audio")
            MouseArea {
                anchors.fill: parent
                acceptedButtons: Qt.RightButton
                onClicked: Mixer.toggleMute(audioButton.sink)
                onWheel: event => { Mixer.step(audioButton.sink, event.angleDelta.y > 0 ? 5 : event.angleDelta.y < 0 ? -5 : 0); event.accepted = true; }
            }
        }
        ControlButton {
            id: connectivityButton
            accent: Theme.palette.toneConnectivity
            compact: true
            symbol: Connectivity.icon
            selected: root.activeView === "connectivity"
            ink: Connectivity.connected ? Theme.palette.toneConnectivity : Theme.palette.muted
            hint: [Connectivity.name].concat(Connectivity.bluetoothDevices.filter(d => d.connected).map(d => d.name)).join("\n")
            Accessible.name: "Connections · " + Connectivity.name
            onClicked: root.requested("connectivity")
            Rectangle { width: 3; height: 3; radius: 1.5; x: parent.width - 7; y: 5; visible: Connectivity.bluetoothConnected > 0; color: Theme.palette.success }
        }
        ControlButton {
            id: batteryButton
            // A desktop with no battery, backlight or profiles has nothing for this sheet.
            visible: Battery.available || Brightness.available || Performance.available
            accent: ink
            compact: true
            fitValue: true
            // A full battery on the charger needs no number; the icon says it.
            readonly property bool settled: Battery.available && (Battery.state === UPowerDeviceState.FullyCharged || Battery.state === UPowerDeviceState.PendingCharge)
            symbol: Battery.icon; value: settled ? "" : Battery.value
            selected: root.activeView === "battery"
            ink: Battery.low ? Battery.ink : Theme.palette.toneBattery
            // While it charges or drains, the time left; settled, the charge the bar leaves out.
            hint: settled ? Battery.value + " · " + Battery.status : Battery.estimate
            Accessible.name: "Battery · " + Battery.status + " · " + Battery.value
            onClicked: root.requested("battery")
        }
        ControlButton {
            id: powerButton
            accent: Theme.palette.tonePower
            compact: true
            symbol: "system-shutdown"; category: "actions"
            ink: Theme.palette.tonePower
            selected: root.activeView === "power"
            Accessible.name: "Power"
            onClicked: root.requested("power")
        }
    }
}
