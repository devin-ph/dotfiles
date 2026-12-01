import QtQuick
import QtQuick.Layouts
import Quickshell.Services.UPower

// The right island's controls: notifications, now playing, the cluster of audio, network and
// battery that opens the control centre, and power.
Item {
    id: root
    // The control whose sheet is open: notifications, media, controlcentre, power or "".
    property string activeView: ""
    signal requested(string view)
    function centerFor(view: string): real {
        const item = view === "notifications" ? notificationsButton : view === "media" ? mediaButton : view === "audio" ? audioButton
            : view === "connectivity" ? connectivityButton : view === "battery" ? batteryButton : view === "controlcentre" ? cluster : powerButton;
        return item.mapToItem(root, item.width / 2, 0).x;
    }
    readonly property real mediaWidth: mediaButton.visible ? mediaButton.width : 0
    readonly property real mediaOffset: mediaButton.offset
    readonly property bool clusterHovered: audioButton.hovered || connectivityButton.hovered || batteryButton.hovered
    readonly property bool clusterDown: audioButton.down || connectivityButton.down || batteryButton.down
    implicitWidth: row.implicitWidth
    height: Theme.barHeight
    // One highlight marks the open control among now playing and the cluster. Moving between
    // them it slides, its leading edge running ahead so that it stretches on the way.
    property string lit: ""
    readonly property Item litItem: lit === "media" ? mediaButton : lit === "controlcentre" ? cluster : null
    readonly property real litLeft: litItem ? row.x + litItem.x : 0
    readonly property real litRight: litItem ? row.x + litItem.x + litItem.width : 0
    // Committed a moment later: one sheet closing and the next opening are a move, not a blink.
    onActiveViewChanged: relight.restart()
    Timer { id: relight; interval: 0; onTriggered: root.relightNow() }
    function relightNow(): void {
        const next = activeView === "media" || activeView === "controlcentre" ? activeView : "";
        if (next === lit) return;
        const was = lit;
        lit = next;
        if (!next) return;
        if (!was) { leftEdge.jump(litLeft); rightEdge.jump(litRight); return; }
        const bar = Theme.springs.bar, soft = {k: bar.k * .45, c: bar.c * .7};
        const rightward = litLeft > leftEdge.value;
        leftEdge.to(litLeft, rightward ? soft : bar);
        rightEdge.to(litRight, rightward ? bar : soft);
    }
    // The control itself changes width (a new title, another digit): follow it.
    onLitLeftChanged: if (litItem) { if (leftEdge.running) leftEdge.target = litLeft; else leftEdge.jump(litLeft); }
    onLitRightChanged: if (litItem) { if (rightEdge.running) rightEdge.target = litRight; else rightEdge.jump(litRight); }
    Spring { id: leftEdge; epsilon: .05 }
    Spring { id: rightEdge; epsilon: .05 }
    Rectangle {
        id: highlight
        x: leftEdge.value
        y: row.y + cluster.y
        width: Math.max(0, rightEdge.value - leftEdge.value)
        height: Theme.barControlHeight
        radius: Theme.controlRadius
        readonly property bool down: root.lit === "media" ? mediaButton.down : root.clusterDown
        color: Theme.fade(Theme.palette.primary, Theme.selectedAlpha + (down ? .06 : 0))
        opacity: root.lit ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.OutCubic } }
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
            // The sliding highlight marks it while its sheet is open.
            joined: root.lit === "media"
            onClicked: root.requested("media")
        }
        // Audio, network and battery read as one control: one hover, one highlight, and a click
        // anywhere opens the control centre. Each icon keeps its own hint and gestures.
        Item {
            id: cluster
            Layout.preferredWidth: clusterRow.implicitWidth
            Layout.preferredHeight: Theme.barControlHeight
            Accessible.role: Accessible.Button
            Accessible.name: "Control centre"
            Accessible.onPressAction: root.requested("controlcentre")
            Rectangle {
                anchors.fill: parent
                radius: Theme.controlRadius
                color: Theme.fade(Theme.palette.text, root.lit === "controlcentre" ? 0 : root.clusterDown ? Theme.pressedAlpha : root.clusterHovered ? Theme.hoverAlpha : 0)
                Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
            }
            Row {
                id: clusterRow
                height: parent.height
                ControlButton {
                    id: audioButton
                    compact: true; joined: true
                    implicitWidth: 30
                    accent: Theme.palette.toneAudio
                    readonly property var sink: Mixer.defaultSink
                    symbol: Mixer.outputIcon
                    ink: Mixer.muted(sink) ? Theme.palette.muted : Theme.palette.toneAudio
                    // Where the sound plays and the microphone listens, with their levels (grey while muted).
                    hint: Mixer.available(sink) ? "" : "Audio unavailable"
                    hintRows: !Mixer.available(sink) ? [] : [sink, Mixer.defaultSource].filter(n => Mixer.available(n))
                        .map(n => ({label: Mixer.place(n), value: Mixer.volume(n) + "%", muted: Mixer.muted(n)}))
                    onHoveredChanged: if (hovered) Mixer.readPorts()
                    Accessible.name: "Audio · " + Mixer.reading(sink)
                    onClicked: root.requested("controlcentre")
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.RightButton
                        onClicked: Mixer.toggleMute(audioButton.sink)
                        onWheel: event => { Mixer.step(audioButton.sink, event.angleDelta.y > 0 ? 5 : event.angleDelta.y < 0 ? -5 : 0); event.accepted = true; }
                    }
                }
                ControlButton {
                    id: connectivityButton
                    compact: true; joined: true
                    implicitWidth: 30
                    accent: Theme.palette.toneConnectivity
                    symbol: Connectivity.icon
                    ink: Connectivity.connected ? Theme.palette.toneConnectivity : Theme.palette.muted
                    hint: [Connectivity.name].concat(Connectivity.bluetoothDevices.filter(d => d.connected).map(d => d.name)).join("\n")
                    Accessible.name: "Connections · " + Connectivity.name
                    onClicked: root.requested("controlcentre")
                    Rectangle { width: 3; height: 3; radius: 1.5; x: parent.width - 7; y: 5; visible: Connectivity.bluetoothConnected > 0; color: Theme.palette.success }
                }
                ControlButton {
                    id: batteryButton
                    // A desktop with no battery has only the glyph's absence to show.
                    visible: Battery.available
                    compact: true; joined: true
                    // A full battery on the charger needs no number; the icon says it.
                    readonly property bool settled: Battery.state === UPowerDeviceState.FullyCharged || Battery.state === UPowerDeviceState.PendingCharge
                    ink: Battery.tone
                    leftPadding: 6; rightPadding: settled ? 6 : 8
                    implicitWidth: batteryContent.implicitWidth + leftPadding + rightPadding
                    // While it charges or drains, the time left; settled, the charge the bar leaves out.
                    hint: settled ? Battery.value + " · " + Battery.status : Battery.estimate
                    Accessible.name: "Battery · " + Battery.status + " · " + Battery.value
                    onClicked: root.requested("controlcentre")
                    contentItem: Item {
                        implicitWidth: batteryContent.implicitWidth
                        Row {
                            id: batteryContent
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6
                            BatteryGlyph {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 16; height: 16
                                charging: Battery.state === UPowerDeviceState.Charging
                                ink: batteryButton.ink
                            }
                            RollingNumber {
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !batteryButton.settled
                                text: Battery.value
                                numeric: true
                                color: batteryButton.ink
                            }
                        }
                    }
                }
            }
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
