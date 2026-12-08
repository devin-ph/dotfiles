import QtQuick
import QtQuick.Layouts

// The right zone's controls on the Shoji top bar, in order: the recording indicator while one runs,
// the input method (VI/EN), the control cluster (microphone while active, audio, network, battery),
// the notification bell and the quiet power glyph. Controls rest in calm neutral ink (Phosphor light);
// active/open state blooms a local 14% accent ink wash + duotone icon in place along
// Theme.springs.reveal (no horizontal sliding highlight across unrelated buttons).
Item {
    id: root
    // The control whose sheet is open: notifications, controlcentre, power or "".
    property string activeView: ""
    signal requested(string view)
    function itemFor(view: string): Item {
        return ({notifications: bellButton, controlcentre: cluster, power: powerButton,
            audio: audioButton, connectivity: networkButton, battery: batteryButton})[view] || null;
    }
    function centerFor(view: string): real {
        const item = itemFor(view) || cluster;
        return item.mapToItem(root, item.width / 2, 0).x;
    }
    // Compatibility properties for callers inspecting bar media metrics (now owned by the Living Centrepiece).
    readonly property real mediaWidth: 0
    readonly property real mediaOffset: 0
    readonly property string lit: ["notifications", "controlcentre", "power"].includes(activeView) ? activeView : ""
    implicitWidth: row.implicitWidth
    height: Theme.barHeight

    RowLayout {
        id: row
        anchors.centerIn: parent
        height: Theme.barHeight; spacing: 0
        RecordingButton { visible: Recorder.recording }
        // The input method fcitx5 types with: calm neutral VI / muted EN typography.
        // A click switches, a right click opens fcitx5's settings.
        ControlButton {
            id: inputButton
            visible: Fcitx.available
            compact: true
            implicitWidth: Theme.barControlHeight
            accent: Theme.palette.primary
            ink: Fcitx.active ? Theme.palette.text : Theme.palette.muted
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
        // A click anywhere opens the control centre; each micro-icon keeps its own Bar hint and gestures.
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
            onDownChanged: clusterPress.to(down ? .975 : 1, Theme.springs.press)
            // Neutral hover/press wash at rest.
            Rectangle {
                anchors.fill: parent
                radius: Theme.controlRadius
                color: Theme.fade(Theme.palette.text, cluster.open ? 0 : cluster.down ? Theme.pressedAlpha : cluster.hovered ? Theme.hoverAlpha : 0)
                Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
            }
            // Local ink bloom in place along Theme.springs.reveal while Control Centre is open.
            Spring { id: clusterBloom; value: 0; target: 0; epsilon: .005 }
            Component.onCompleted: clusterBloom.jump(open ? 1 : 0)
            onOpenChanged: clusterBloom.to(open ? 1 : 0, Theme.springs.reveal)
            Rectangle {
                anchors.fill: parent
                radius: Theme.controlRadius
                color: Theme.fade(Theme.palette.primary, Theme.selectedAlpha + (cluster.down ? .04 : 0))
                opacity: Math.max(0, Math.min(1, clusterBloom.value))
                scale: 0.92 + 0.08 * opacity
                visible: opacity > .005
            }
            Row {
                id: clusterRow
                height: parent.height
                // While an app captures the microphone: neutral ink, muted with a slash while muted.
                ControlButton {
                    id: micButton
                    visible: Mixer.listening.length > 0
                    compact: true; joined: true; allowHint: true
                    readonly property bool off: Mixer.micMuted
                    accent: Theme.palette.primary
                    symbol: off ? "local/microphone-slash" : "local/microphone"
                    ink: off ? Theme.palette.muted : cluster.open ? Theme.palette.primary : Theme.palette.text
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
                    compact: true; joined: true; allowHint: true
                    accent: Theme.palette.primary
                    readonly property var sink: Mixer.output
                    symbol: Mixer.outputIcon
                    ink: Mixer.muted(sink) ? Theme.palette.muted : cluster.open ? Theme.palette.primary : Theme.palette.text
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
                    compact: true; joined: true; allowHint: true
                    accent: Theme.palette.primary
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
                    ink: !(Connectivity.connected || connecting) ? Theme.palette.muted : cluster.open ? Theme.palette.primary : Theme.palette.text
                    selected: cluster.open
                    hint: connecting ? "Connecting" : Connectivity.portal ? Connectivity.name + " · Sign in to the network"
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
                    compact: true; joined: true; allowHint: true
                    implicitWidth: Theme.barControlHeight
                    ink: Battery.low ? Battery.ink : Battery.plugged ? Theme.palette.success : cluster.open ? Theme.palette.primary : Theme.palette.text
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
        // Calm neutral notification bell with subtle unread dot; muted under do not disturb (right click toggles).
        ControlButton {
            id: bellButton
            compact: true; allowHint: true
            accent: Theme.palette.primary
            symbol: Notifications.dnd ? "status/notifications-disabled" : "legacy/preferences-system-notifications"
            selected: root.activeView === "notifications"
            ink: Notifications.dnd ? Theme.palette.muted : selected ? Theme.palette.primary : Theme.palette.text
            // The count: the badge only says some exist.
            hint: Notifications.count === 0 ? "" : Notifications.count === 1 ? "1 notification" : Notifications.count + " notifications"
            Accessible.name: "Notifications · " + Notifications.count + (Notifications.dnd ? " · Do not disturb" : "")
            onClicked: root.requested("notifications")
            Rectangle {
                width: 5; height: 5; radius: 2.5
                x: parent.width - 11; y: 6
                color: Theme.palette.primary
                border.width: 1; border.color: Theme.palette.bar
                scale: Notifications.count > 0 && !Notifications.dnd ? 1 : 0
                visible: scale > 0
                Behavior on scale { NumberAnimation { duration: Theme.motionPopup; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveGlass } }
            }
            MouseArea {
                anchors.fill: parent; acceptedButtons: Qt.RightButton
                onClicked: Notifications.setDnd(!Notifications.dnd)
            }
        }
        // Quiet power glyph resting in muted neutral ink; local ink bloom when open.
        ControlButton {
            id: powerButton
            compact: true
            accent: Theme.palette.primary
            symbol: "system-shutdown"; category: "actions"
            ink: selected ? Theme.palette.primary : Theme.palette.muted
            selected: root.activeView === "power"
            Accessible.name: "Power"
            onClicked: root.requested("power")
        }
    }
}
