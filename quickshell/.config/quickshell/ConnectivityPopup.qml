pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking
import Quickshell.Bluetooth

PopupSheet {
    id: root
    tone: Theme.palette.toneConnectivity
    title: "Connections"
    surfaceWidth: 400
    property string section: "network"
    property string error: ""
    property var pending: null
    property var passwordNetwork: null
    property var bluetoothPending: null
    property bool bluetoothDesired: false
    property bool confirmDisconnect: false
    property bool radioRequested: false
    property bool pskTried: false
    property string bluetoothAction: ""
    // The list on screen keeps its radio searching: Wi-Fi scans while the network list shows,
    // Bluetooth discovers while the device list shows. Both stop when the sheet closes.
    function updateSearch(): void {
        Connectivity.scanRequested = visible && section === "network";
        Connectivity.discoveryRequested = visible && section === "bluetooth";
    }
    onSectionChanged: updateSearch()
    function toggleWifi(): void { radioRequested = !Connectivity.wifiEnabled; error = ""; Networking.wifiEnabled = radioRequested; radioTimeout.restart(); }
    onOpened: { Brightness.refresh(); error = ""; }
    Connections {
        target: root
        function onVisibleChanged(): void {
            root.updateSearch();
            if (!root.visible) { root.restorePairable(); root.passwordNetwork = null; root.confirmDisconnect = false; btTimeout.stop(); radioTimeout.stop(); }
        }
    }
    function canUsePassword(network: var): bool { return !!network && [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(network.security); }
    function openNetwork(network: var): bool { return !!network && (network.security === WifiSecurityType.Open || network.security === WifiSecurityType.Owe); }
    // A saved or open network connects straight away; a new secured one asks for its password
    // first. Enterprise (EAP) networks need a full profile, which only the settings tool makes.
    function connectNetwork(network: var): void {
        if (!Connectivity.networks.includes(network) || network.stateChanging || network.connected) return;
        error = ""; confirmDisconnect = false;
        if (!network.known && canUsePassword(network)) { passwordNetwork = network; pskTried = false; return; }
        if (!network.known && !openNetwork(network)) { passwordNetwork = null; error = "This network needs an enterprise login. Use Network settings…"; return; }
        pending = network; passwordNetwork = null; pskTried = false; network.connect();
    }
    Connections {
        target: root.pending
        function onConnectionFailed(reason): void {
            const auth = [ConnectionFailReason.NoSecrets, ConnectionFailReason.WifiClientFailed, ConnectionFailReason.WifiAuthTimeout].includes(reason);
            if (auth && root.canUsePassword(root.pending)) {
                root.passwordNetwork = root.pending;
                root.error = root.pskTried || reason !== ConnectionFailReason.NoSecrets ? "Wrong password. Try again." : "Enter the network password.";
            } else root.error = "Connection failed · " + ConnectionFailReason.toString(reason);
        }
        function onConnectedChanged(): void { if (root.pending && root.pending.connected) { root.error = ""; root.passwordNetwork = null; } }
    }
    // Pair → trust → connect, for a nearby device; connect or disconnect for a paired one.
    function chooseDevice(device: var): void {
        error = ""; btTimeout.stop();
        if (device.pairing) { device.cancelPair(); bluetoothPending = null; return; }
        bluetoothPending = device;
        if (!device.paired) {
            // The adapter is pairable only for the attempt, then goes back as it was.
            const adapter = Connectivity.adapter;
            if (adapter && !adapter.pairable) { adapter.pairable = true; madePairable = adapter; }
            bluetoothAction = "pair"; device.pair(); btTimeout.interval = 40000;
        }
        else { bluetoothAction = "connect"; bluetoothDesired = !device.connected; if (bluetoothDesired) device.trusted = true; device.connected = bluetoothDesired; btTimeout.interval = 20000; }
        btTimeout.restart();
    }
    property var madePairable: null
    function restorePairable(): void { if (madePairable) madePairable.pairable = false; madePairable = null; }
    function finishBluetooth(): void { finishBluetoothKeepError(); error = ""; }
    Connections {
        target: root.bluetoothPending
        function onPairedChanged(): void {
            const d = root.bluetoothPending;
            if (!d || root.bluetoothAction !== "pair" || !d.paired) return;
            d.trusted = true;
            root.restorePairable();
            root.bluetoothAction = "connect"; root.bluetoothDesired = true; d.connect(); btTimeout.interval = 20000; btTimeout.restart();
        }
        function onPairingChanged(): void { if (root.bluetoothPending && root.bluetoothAction === "pair" && !root.bluetoothPending.pairing) pairCheck.restart(); }
        function onConnectedChanged(): void {
            if (root.bluetoothPending && root.bluetoothAction === "connect" && root.bluetoothPending.connected === root.bluetoothDesired) root.finishBluetooth();
        }
    }
    // Pairing ended: give BlueZ a moment to report `paired` before calling it a failure.
    Timer { id: pairCheck; interval: 1500; onTriggered: if (root.bluetoothPending && root.bluetoothAction === "pair" && !root.bluetoothPending.paired && !root.bluetoothPending.pairing) { root.error = "Pairing failed. Put the device in pairing mode and try again."; root.finishBluetoothKeepError(); } }
    function finishBluetoothKeepError(): void { btTimeout.stop(); bluetoothPending = null; bluetoothAction = ""; restorePairable(); }
    Timer { id: radioTimeout; interval: 4000; onTriggered: if (Connectivity.wifiEnabled !== root.radioRequested) root.error = "Wi-Fi change was not accepted. Check system permissions or the hardware switch." }
    Timer { id: btTimeout; interval: 20000; onTriggered: { if (root.bluetoothPending && root.bluetoothPending.pairing) root.bluetoothPending.cancelPair(); root.error = "Bluetooth request did not complete. Check the device and try again."; root.finishBluetoothKeepError(); } }
    // Only a problem is worth a line in the heading; working internet needs no caption.
    subtitle: Connectivity.connected && [NetworkConnectivity.Portal, NetworkConnectivity.Limited, NetworkConnectivity.None].includes(Networking.connectivity) ? Connectivity.reachability : ""
    sheetBody: Column {
        id: body
        spacing: 14
        RowLayout {
            width: parent.width; spacing: 10
            ConnectionTile {
                Layout.fillWidth: true; Layout.preferredWidth: 1
                symbol: Connectivity.icon; title: Connectivity.wired ? "Ethernet" : "Wi-Fi"
                detail: Connectivity.connected ? Connectivity.name + (Connectivity.wired ? "" : " · " + Math.round(Connectivity.strength * 100) + "%")
                    : !Connectivity.available ? "Unavailable" : !Connectivity.wifiHardwareEnabled ? "Hardware blocked" : Connectivity.wifiEnabled ? "Not connected" : "Off"
                on: Connectivity.wifiEnabled
                selected: root.section === "network"
                available: Connectivity.available && !!Connectivity.wifi && Connectivity.wifiHardwareEnabled
                Keys.forwardTo: [root.keyScope]
                onChosen: { root.section = "network"; root.passwordNetwork = null; }
                onToggled: root.toggleWifi()
            }
            ConnectionTile {
                Layout.fillWidth: true; Layout.preferredWidth: 1
                symbol: Connectivity.adapter && Connectivity.adapter.enabled ? "bluetooth-active" : "bluetooth-disabled"
                title: "Bluetooth"
                detail: !Connectivity.adapter ? "Unavailable" : !Connectivity.adapter.enabled ? "Off"
                    : Connectivity.bluetoothConnected ? Connectivity.bluetoothConnected + (Connectivity.bluetoothConnected === 1 ? " device" : " devices") : "No devices"
                on: !!Connectivity.adapter && Connectivity.adapter.enabled
                selected: root.section === "bluetooth"
                available: !!Connectivity.adapter
                Keys.forwardTo: [root.keyScope]
                onChosen: { root.section = "bluetooth"; root.passwordNetwork = null; }
                onToggled: Connectivity.adapter.enabled = !Connectivity.adapter.enabled
            }
        }
        Column {
            width: parent.width; spacing: Theme.gap; visible: root.section === "network"
            RowLayout {
                width: parent.width; spacing: Theme.gap
                UiText { leftPadding: 4; Layout.fillWidth: true; role: "overline"; text: "Networks" }
                UiText { rightPadding: 4; role: "supporting"; visible: Connectivity.scanning; text: "Scanning…" }
            }
            ScrollView {
                id: networksScroll
                width: parent.width; height: Math.min(220, networkList.implicitHeight)
                visible: Connectivity.wifiEnabled && Connectivity.networks.length > 0
                clip: true; contentWidth: availableWidth
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                Column {
                    id: networkList
                    width: networksScroll.availableWidth; spacing: 2
                    Repeater {
                        model: Connectivity.networks
                        delegate: ActionRow {
                            required property var modelData
                            width: parent.width; implicitHeight: 40
                            text: modelData.name || "Hidden network"
                            symbol: Connectivity.signalIcon(modelData.signalStrength)
                            selected: modelData.connected || modelData === root.passwordNetwork
                            // The network in use sits on the faint selection fill.
                            ink: selected ? Theme.palette.bright : Theme.palette.text
                            accent: selected ? Theme.palette.selectionFill : root.tone
                            enabled: !modelData.stateChanging && !modelData.connected
                            detail: modelData.connected ? "Connected" : modelData.stateChanging ? "Connecting…" : modelData.known ? "Saved"
                                : root.openNetwork(modelData) ? "Open" : root.canUsePassword(modelData) ? "Secured" : "Enterprise"
                            opacity: modelData.connected || enabled ? 1 : Theme.disabledOpacity
                            onClicked: root.connectNetwork(modelData)
                        }
                    }
                }
            }
            UiText { width: parent.width; visible: Connectivity.wifiEnabled && !Connectivity.networks.length; text: Connectivity.scanning ? "Looking for nearby networks…" : "No networks found nearby."; wrapMode: Text.Wrap; role: "supporting" }
            Column {
                width: parent.width; spacing: Theme.gap; visible: !!root.passwordNetwork
                onVisibleChanged: {
                    if (visible) Qt.callLater(() => { if (root.visible && root.passwordNetwork) password.forceActiveFocus(); });
                    else password.clear();
                }
                UiText { width: parent.width; text: root.passwordNetwork ? "Password for " + root.passwordNetwork.name : ""; elide: Text.ElideRight; role: "supporting" }
                TextField {
                    id: password
                    width: parent.width; implicitHeight: Theme.controlHeight
                    echoMode: TextInput.Password; placeholderText: "Network password"; placeholderTextColor: Theme.palette.muted; selectByMouse: true
                    font.family: Theme.uiFont; font.pixelSize: Theme.typeScale.body; color: Theme.palette.text
                    selectionColor: Theme.palette.selectionFill; selectedTextColor: Theme.palette.onSelection
                    background: Rectangle { radius: Theme.controlRadius; color: Theme.palette.cardRaised; border.width: 1; border.color: password.focus ? Theme.palette.focus : Theme.palette.edge }
                    onAccepted: passwordConnect.clicked()
                }
                RowLayout {
                    width: parent.width; spacing: Theme.gap
                    ControlButton { text: "Cancel"; Layout.fillWidth: true; onClicked: { password.clear(); root.passwordNetwork = null; root.error = ""; root.focusContent(); } }
                    ControlButton {
                        id: passwordConnect; text: "Connect"; Layout.fillWidth: true
                        enabled: !!root.passwordNetwork && (root.passwordNetwork.security === WifiSecurityType.Sae ? password.text.length > 0 && password.text.length <= 63 : (password.text.length >= 8 && password.text.length <= 63) || /^[0-9a-fA-F]{64}$/.test(password.text))
                        onClicked: {
                            if (!enabled || !root.canUsePassword(root.passwordNetwork)) return;
                            root.pending = root.passwordNetwork; root.pskTried = true; root.pending.connectWithPsk(password.text); password.clear(); root.passwordNetwork = null; root.error = ""; root.focusContent();
                        }
                    }
                }
            }
            RowLayout {
                width: parent.width; spacing: Theme.gap
                ControlButton { text: "Network settings…"; Layout.fillWidth: true; accent: root.tone; onClicked: { root.visible = false; Quickshell.execDetached(["/usr/bin/kitty", "/usr/bin/nmtui"]); } }
                ControlButton { text: "Disconnect…"; accent: Theme.palette.critical; enabled: Connectivity.connected; Layout.fillWidth: true; onClicked: root.confirmDisconnect = !root.confirmDisconnect }
            }
            RowLayout {
                width: parent.width; spacing: Theme.gap; visible: root.confirmDisconnect
                UiText { text: "Disconnect this network?"; Layout.fillWidth: true; role: "supporting" }
                ControlButton { text: "Cancel"; implicitWidth: 66; onClicked: root.confirmDisconnect = false }
                ControlButton { text: "Disconnect"; implicitWidth: 92; ink: Theme.palette.critical; accent: Theme.palette.critical; onClicked: { if (Connectivity.active) Connectivity.active.disconnect(); root.confirmDisconnect = false; } }
            }
        }
        Column {
            width: parent.width; spacing: Theme.gap; visible: root.section === "bluetooth"
            RowLayout {
                width: parent.width; spacing: Theme.gap
                UiText { leftPadding: 4; Layout.fillWidth: true; role: "overline"; text: "Devices" }
                UiText { rightPadding: 4; role: "supporting"; visible: Connectivity.discovering; text: "Searching…" }
            }
            ScrollView {
                id: devicesScroll
                width: parent.width; height: Math.min(220, deviceList.implicitHeight); clip: true; contentWidth: availableWidth
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                Column {
                    id: deviceList
                    width: devicesScroll.availableWidth; spacing: 2
                    Repeater {
                        model: Connectivity.bluetoothListed
                        delegate: ActionRow {
                            required property var modelData
                            width: parent.width; implicitHeight: 40
                            text: modelData.name || modelData.deviceName || "Bluetooth device"; symbol: ["audio-headphones","audio-headset","input-keyboard","input-mouse","phone","computer"].includes(modelData.icon) ? "devices/" + modelData.icon : "status/bluetooth-active"
                            selected: modelData.connected
                            // The device in use sits on the faint selection fill.
                            ink: selected ? Theme.palette.bright : Theme.palette.text
                            accent: selected ? Theme.palette.selectionFill : root.tone
                            detail: modelData.pairing ? "Pairing… · cancel" : modelData.state === BluetoothDeviceState.Connecting ? "Connecting…"
                                : modelData.state === BluetoothDeviceState.Disconnecting ? "Disconnecting…"
                                : modelData.connected ? "Connected" + (modelData.batteryAvailable ? " · " + Math.round(modelData.battery * 100) + "%" : "")
                                : modelData.blocked ? "Blocked" : modelData.paired ? "Paired" : "Pair"
                            enabled: !modelData.blocked && modelData.state !== BluetoothDeviceState.Connecting && modelData.state !== BluetoothDeviceState.Disconnecting
                            opacity: enabled ? 1 : Theme.disabledOpacity
                            onClicked: root.chooseDevice(modelData)
                        }
                    }
                }
            }
            UiText { width: parent.width; role: "supporting"; wrapMode: Text.Wrap; text: !Connectivity.adapter ? "No Bluetooth adapter. Check bluetooth.service; if it started after the shell, restart the shell." : !Connectivity.adapter.enabled ? "Bluetooth is off."
                    : !Connectivity.bluetoothListed.length ? (Connectivity.discovering ? "Looking for nearby devices…" : "No devices found nearby.")
                    : ""
                visible: text.length > 0 }
        }
        UiText { width: parent.width; text: root.error; visible: text.length > 0; color: Theme.palette.warning; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight }
    }
}
