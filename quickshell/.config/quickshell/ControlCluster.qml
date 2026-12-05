import QtQuick
import QtQuick.Layouts

// The right island's controls, in order: the recording while one runs, now playing, the input
// method, the control cluster (the microphone while an app listens, audio, network, battery), the bell and power. Every
// icon control is 32 px with no gap between them, so the icons sit at one even pitch; the cluster reads
// as one control by its shared hover and press. Its icons show their state and no figures: the
// left island reads, the right one controls. One highlight slides to the control whose sheet is
// open, in that control's tone.
Item {
    id: root
    // The control whose sheet is open: notifications, media, controlcentre, power or "".
    property string activeView: ""
    signal requested(string view)
    function itemFor(view: string): Item {
        return ({notifications: bellButton, media: mediaButton, controlcentre: cluster, power: powerButton,
            audio: audioButton, connectivity: networkButton, battery: batteryButton})[view] || null;
    }
    function centerFor(view: string): real {
        const item = itemFor(view) || powerButton;
        return item.mapToItem(root, item.width / 2, 0).x;
    }
    readonly property real mediaWidth: mediaButton.visible ? mediaButton.width : 0
    readonly property real mediaOffset: mediaButton.offset
    readonly property string lit: highlight.key
    readonly property Item litItem: ["notifications", "media", "controlcentre", "power"].includes(activeView) ? itemFor(activeView) : null
    implicitWidth: row.implicitWidth
    height: Theme.barHeight
    IslandHighlight {
        id: highlight
        key: root.litItem ? root.activeView : ""
        leftEdge: root.litItem ? row.x + root.litItem.x : 0
        rightEdge: root.litItem ? row.x + root.litItem.x + root.litItem.width : 0
        y: row.y + (row.height - height) / 2
        tone: ({media: Media.tone, notifications: Theme.palette.toneNotifications, power: Theme.palette.tonePower})[lit] || Theme.palette.primary
        down: !!root.litItem && root.litItem.down
    }
    RowLayout {
        id: row
        anchors.centerIn: parent
        height: Theme.barHeight; spacing: 0
        RecordingButton { visible: Recorder.recording }
        MediaButton {
            id: mediaButton
            selected: root.activeView === "media"
            onClicked: root.requested("media")
        }
        // The input method fcitx5 types with: its code in the tone while Vietnamese types, grey on
        // the plain keyboard. A click switches, a right click opens fcitx5's settings.
        ControlButton {
            id: inputButton
            visible: Fcitx.available
            compact: true
            implicitWidth: Theme.barControlHeight
            accent: Theme.palette.toneInput
            ink: Fcitx.active ? Theme.palette.toneInput : Theme.palette.muted
            hint: Fcitx.label
            Accessible.name: "Input method · " + Fcitx.label
            onClicked: Fcitx.toggle()
            contentItem: Item {
                UiText {
                    anchors.centerIn: parent
                    text: Fcitx.code; role: "label"
                    color: inputButton.ink
                }
            }
            MouseArea {
                anchors.fill: parent; acceptedButtons: Qt.RightButton
                onClicked: Fcitx.configure()
            }
        }
        // A click anywhere opens the control centre; each icon keeps its own hint and gestures.
        Item {
            id: cluster
            readonly property bool hovered: micButton.hovered || audioButton.hovered || networkButton.hovered || batteryButton.hovered
            readonly property bool down: micButton.down || audioButton.down || networkButton.down || batteryButton.down
            readonly property bool open: root.activeView === "controlcentre"
            Layout.preferredWidth: clusterRow.implicitWidth
            Layout.preferredHeight: Theme.barControlHeight
            Accessible.role: Accessible.Button
            Accessible.name: "Control centre"
            Accessible.onPressAction: root.requested("controlcentre")
            Spring { id: clusterPress; value: 1; target: 1; epsilon: .0005 }
            scale: clusterPress.value
            onDownChanged: clusterPress.to(down ? .96 : 1, Theme.springs.press)
            Rectangle {
                anchors.fill: parent
                radius: Theme.controlRadius
                color: Theme.fade(Theme.palette.text, cluster.open ? 0 : cluster.down ? Theme.pressedAlpha : cluster.hovered ? Theme.hoverAlpha : 0)
                Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
            }
            Row {
                id: clusterRow
                height: parent.height
                // While an app captures the microphone: its icon, grey with a slash while muted.
                ControlButton {
                    id: micButton
                    visible: Mixer.listening.length > 0
                    compact: true; joined: true
                    readonly property bool off: Mixer.micMuted
                    accent: Theme.palette.toneAudio
                    symbol: off ? "local/microphone-slash" : "local/microphone"
                    ink: off ? Theme.palette.muted : Theme.palette.toneAudio
                    selected: cluster.open
                    hint: Mixer.listening.map(n => Mixer.label(n)).filter((name, i, all) => all.indexOf(name) === i).join(", ")
                    Accessible.name: "Microphone in use · " + hint + (off ? " · muted" : "")
                    onClicked: root.requested("controlcentre")
                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.RightButton
                        onClicked: Mixer.toggleMicMute()
                    }
                }
                ControlButton {
                    id: audioButton
                    compact: true; joined: true
                    accent: Theme.palette.toneAudio
                    readonly property var sink: Mixer.output
                    symbol: Mixer.outputIcon
                    ink: Mixer.muted(sink) ? Theme.palette.muted : Theme.palette.toneAudio
                    selected: cluster.open
                    // Where the sound plays and the microphone listens, with their levels (grey while muted).
                    hint: Mixer.available(sink) ? "" : "Audio unavailable"
                    hintRows: !Mixer.available(sink) ? [] : [sink, Mixer.microphone].filter(n => Mixer.available(n))
                        .map(n => ({label: Mixer.deviceName(n), value: Mixer.volume(n) + "%", muted: n === sink ? Mixer.muted(n) : Mixer.micMuted}))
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
                // Wi-Fi's arcs light one after another while it connects; a warning dot marks a
                // network without internet or behind a sign-in page.
                ControlButton {
                    id: networkButton
                    compact: true; joined: true
                    accent: Theme.palette.toneConnectivity
                    readonly property bool connecting: !Connectivity.wired && Connectivity.wifiBusy
                    readonly property bool blocked: Connectivity.portal || Connectivity.limited
                    property int phase: 0
                    Timer {
                        running: networkButton.connecting
                        interval: 420; repeat: true
                        onTriggered: networkButton.phase = (networkButton.phase + 1) % 3
                        onRunningChanged: networkButton.phase = 0
                    }
                    symbol: connecting ? ["local/wifi-low", "local/wifi-medium", "local/wifi-high"][phase] : Connectivity.icon
                    ink: Connectivity.connected || connecting ? Theme.palette.toneConnectivity : Theme.palette.muted
                    selected: cluster.open
                    hint: connecting ? "Connecting…" : Connectivity.portal ? Connectivity.name + " · Sign in to the network"
                        : Connectivity.limited ? Connectivity.name + " · No internet"
                        : Connectivity.name + (Connectivity.speed ? "\n" + Connectivity.speed : "")
                    Accessible.name: "Network · " + hint.replace("\n", " · ")
                    onClicked: root.requested("controlcentre")
                    Rectangle {
                        visible: networkButton.blocked
                        width: 6; height: 6; radius: 3
                        x: parent.width - 9; y: 5
                        color: Theme.palette.warning
                        border.width: 1; border.color: Theme.palette.bar
                    }
                }
                ControlButton {
                    id: batteryButton
                    // A desktop with no battery has only the glyph's absence to show.
                    visible: Battery.available
                    compact: true; joined: true
                    implicitWidth: Theme.barControlHeight
                    ink: Battery.tone
                    hint: Battery.value + " · " + Battery.estimate
                    Accessible.name: "Battery · " + hint
                    onClicked: root.requested("controlcentre")
                    contentItem: Item {
                        BatteryGlyph {
                            anchors.centerIn: parent
                            width: 22; height: 12
                            ink: batteryButton.ink
                        }
                    }
                }
            }
        }
        // The bell keeps its tone with nothing to read; the dot says something is unread. Grey only
        // with do not disturb, which a right click switches.
        ControlButton {
            id: bellButton
            compact: true; islandHighlight: true
            accent: Theme.palette.toneNotifications
            symbol: Notifications.dnd ? "status/notifications-disabled" : "legacy/preferences-system-notifications"
            selected: root.activeView === "notifications"
            ink: Notifications.dnd ? Theme.palette.muted : Theme.palette.toneNotifications
            // The count: the badge only says some exist.
            hint: Notifications.count === 0 ? "" : Notifications.count === 1 ? "1 notification" : Notifications.count + " notifications"
            Accessible.name: "Notifications · " + Notifications.count + (Notifications.dnd ? " · Do not disturb" : "")
            onClicked: root.requested("notifications")
            Rectangle {
                width: 6; height: 6; radius: 3
                x: parent.width - 12; y: 6
                color: Theme.palette.highlight
                border.width: 1; border.color: Theme.palette.bar
                scale: Notifications.count > 0 && !Notifications.dnd ? 1 : 0
                visible: scale > 0
                Behavior on scale { NumberAnimation { duration: Theme.motionPopup; easing.type: Easing.OutQuint } }
            }
            MouseArea {
                anchors.fill: parent; acceptedButtons: Qt.RightButton
                onClicked: Notifications.setDnd(!Notifications.dnd)
            }
        }
        ControlButton {
            id: powerButton
            compact: true; islandHighlight: true
            accent: Theme.palette.tonePower
            symbol: "system-shutdown"; category: "actions"
            ink: Theme.palette.tonePower
            selected: root.activeView === "power"
            Accessible.name: "Power"
            onClicked: root.requested("power")
        }
    }
}
