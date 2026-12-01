pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import Quickshell.Bluetooth

// The control centre's Bluetooth panel: paired devices and those nearby (discovered while it
// shows); a click pairs, connects or disconnects. A connected device shows its battery, and
// offers to disconnect when touched. Its switch is in the panel's header.
Column {
    id: root
    property Item keyScope: null
    readonly property color sheetTone: Theme.palette.toneConnectivity
    readonly property var forward: keyScope ? [keyScope] : []
    property string error: ""
    property var pending: null
    property bool desired: false
    property string action: ""
    property var madePairable: null
    spacing: Theme.gap
    Component.onCompleted: Connectivity.discoveryRequested = true
    Component.onDestruction: { Connectivity.discoveryRequested = false; restorePairable(); }
    // Pair → trust → connect, for a nearby device; connect or disconnect for a paired one.
    function chooseDevice(device: var): void {
        error = ""; timeout.stop();
        if (device.pairing) { device.cancelPair(); pending = null; return; }
        pending = device;
        if (!device.paired) {
            // The adapter is pairable only for the attempt, then goes back as it was.
            const adapter = Connectivity.adapter;
            if (adapter && !adapter.pairable) { adapter.pairable = true; madePairable = adapter; }
            action = "pair"; device.pair(); timeout.interval = 40000;
        }
        else { action = "connect"; desired = !device.connected; if (desired) device.trusted = true; device.connected = desired; timeout.interval = 20000; }
        timeout.restart();
    }
    function restorePairable(): void { if (madePairable) madePairable.pairable = false; madePairable = null; }
    function finish(): void { timeout.stop(); pending = null; action = ""; restorePairable(); }
    Connections {
        target: root.pending
        function onPairedChanged(): void {
            const d = root.pending;
            if (!d || root.action !== "pair" || !d.paired) return;
            d.trusted = true;
            root.restorePairable();
            root.action = "connect"; root.desired = true; d.connect(); timeout.interval = 20000; timeout.restart();
        }
        function onPairingChanged(): void { if (root.pending && root.action === "pair" && !root.pending.pairing) pairCheck.restart(); }
        function onConnectedChanged(): void {
            if (root.pending && root.action === "connect" && root.pending.connected === root.desired) { root.finish(); root.error = ""; }
        }
    }
    // Pairing ended: give BlueZ a moment to report `paired` before calling it a failure.
    Timer { id: pairCheck; interval: 1500; onTriggered: if (root.pending && root.action === "pair" && !root.pending.paired && !root.pending.pairing) { root.error = "Pairing failed. Put the device in pairing mode and try again."; root.finish(); } }
    Timer { id: timeout; interval: 20000; onTriggered: { if (root.pending && root.pending.pairing) root.pending.cancelPair(); root.error = "Bluetooth request did not complete. Check the device and try again."; root.finish(); } }
    ScrollView {
        id: devicesScroll
        width: parent.width; height: Math.min(220, deviceList.implicitHeight); clip: true; contentWidth: availableWidth
        visible: Connectivity.bluetoothOn && Connectivity.bluetoothListed.length > 0
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        Column {
            id: deviceList
            width: devicesScroll.availableWidth; spacing: 2
            Repeater {
                model: Connectivity.bluetoothListed
                delegate: ActionRow {
                    required property var modelData
                    width: parent.width; implicitHeight: 40
                    Keys.forwardTo: root.forward
                    text: modelData.name || modelData.deviceName || "Bluetooth device"; symbol: ["audio-headphones","audio-headset","input-keyboard","input-mouse","phone","computer"].includes(modelData.icon) ? "devices/" + modelData.icon : "status/bluetooth-active"
                    selected: modelData.connected
                    // The device in use sits on the faint selection fill.
                    ink: selected ? Theme.palette.bright : Theme.palette.text
                    accent: selected ? Theme.palette.selectionFill : Theme.toneFor(root)
                    detail: modelData.pairing ? "Pairing… · cancel" : modelData.state === BluetoothDeviceState.Connecting ? "Connecting…"
                        : modelData.state === BluetoothDeviceState.Disconnecting ? "Disconnecting…"
                        : modelData.connected ? (hovered || visualFocus ? "Disconnect" : modelData.batteryAvailable ? Math.round(modelData.battery * 100) + "%" : "")
                        : modelData.blocked ? "Blocked" : modelData.paired ? "Paired" : "Pair"
                    enabled: !modelData.blocked && modelData.state !== BluetoothDeviceState.Connecting && modelData.state !== BluetoothDeviceState.Disconnecting
                    opacity: enabled ? 1 : Theme.disabledOpacity
                    onClicked: root.chooseDevice(modelData)
                }
            }
        }
    }
    UiText {
        width: parent.width; role: "supporting"; wrapMode: Text.Wrap
        text: !Connectivity.adapter ? "No Bluetooth adapter. Check bluetooth.service; if it started after the shell, restart the shell." : !Connectivity.bluetoothOn || Connectivity.bluetoothListed.length ? ""
            : Connectivity.discovering ? "Looking for nearby devices…" : "No devices found nearby."
        visible: text.length > 0
    }
    UiText { width: parent.width; text: root.error; visible: text.length > 0; color: Theme.palette.warning; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight }
}
