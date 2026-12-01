pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Io

Singleton {
    id: root
    readonly property var devices: Networking.devices.values
    readonly property var wifi: devices.find(d => d.type === DeviceType.Wifi && d.connected) || devices.find(d => d.type === DeviceType.Wifi) || null
    readonly property var wired: devices.find(d => d.type === DeviceType.Wired && d.connected) || null
    readonly property bool available: Networking.backend !== NetworkBackendType.None && devices.length > 0
    readonly property bool wifiEnabled: Networking.wifiEnabled
    readonly property bool wifiHardwareEnabled: Networking.wifiHardwareEnabled
    readonly property var networks: wifi ? wifi.networks.values.slice().sort((a,b) => Number(b.connected)-Number(a.connected) || Number(b.known)-Number(a.known) || b.signalStrength-a.signalStrength || a.name.localeCompare(b.name)) : []
    readonly property var wifiActive: networks.find(n => n.connected) || null
    readonly property var active: wired ? wired.network : wifiActive
    readonly property bool connected: !!active && active.connected
    readonly property real strength: !wired && active ? active.signalStrength : 0
    readonly property string name: connected ? active.name : !available ? "Network unavailable" : !wifiEnabled ? "Wi-Fi off" : "Not connected"
    readonly property string reachability: !connected ? "No active connection" : Networking.connectivity === NetworkConnectivity.Full ? "Internet access available"
        : Networking.connectivity === NetworkConnectivity.Portal ? "Network sign-in required" : Networking.connectivity === NetworkConnectivity.Limited ? "Limited network access"
        : Networking.connectivity === NetworkConnectivity.None ? "No internet access reported" : "Internet access not checked"
    // Connected, but NetworkManager's check finds no way out: a captive portal asks to sign in
    // (a library or café network), or the network has no internet at all.
    readonly property bool portal: connected && Networking.connectivity === NetworkConnectivity.Portal
    readonly property bool limited: connected && (Networking.connectivity === NetworkConnectivity.Limited || Networking.connectivity === NetworkConnectivity.None)
    // Signing in: NetworkManager's own check page in the browser, which the portal redirects to
    // its login page.
    property string checkUri: "http://ping.archlinux.org/nm-check.txt"
    function signIn(): void { Quickshell.execDetached(["xdg-open", checkUri]); }
    Process {
        command: ["sh", "-c", "NetworkManager --print-config 2>/dev/null | sed -n 's/^uri=//p' | head -n 1"]
        running: true
        stdout: StdioCollector { onStreamFinished: { const uri = text.trim(); if (/^http:\/\//.test(uri)) root.checkUri = uri; } }
    }
    // signalStrength is 0..1. Excellent shows three arcs, good two, ok and weak one.
    function signalIcon(strength: real): string { return "network-wireless-signal-" + (strength >= .7 ? "excellent" : strength >= .45 ? "good" : strength >= .2 ? "ok" : "weak"); }
    // Wi-Fi's own state (the control centre's Wi-Fi tile), and the connection in use (the bar).
    readonly property string wifiIcon: !available ? "network-error" : !wifiEnabled ? "network-wireless-disabled"
        : wifiActive ? signalIcon(wifiActive.signalStrength) : "network-wireless-offline"
    readonly property string icon: available && wired ? "devices/network-wired" : wifiIcon
    readonly property bool wifiUsable: available && !!wifi && wifiHardwareEnabled
    // Always Wi-Fi's own state; a wired connection in use shows instead of the network.
    readonly property string wifiDetail: connected && wired ? "Ethernet · " + name
        : wifiBusy ? "Connecting…"
        : connected ? name + " · " + Math.round(strength * 100) + "%"
        : !available ? "Unavailable" : !wifiHardwareEnabled ? "Hardware blocked" : wifiEnabled ? "Not connected" : "Off"
    // Busy while a network connects, and from switching the radio on until it joins one.
    property bool joining: false
    readonly property bool wifiBusy: wifiEnabled && (joining || networks.some(n => n.stateChanging))
    function setWifi(on: bool): void {
        Networking.wifiEnabled = on;
        joining = on && !connected;
        if (joining) joinTimeout.restart();
    }
    onConnectedChanged: if (connected) joining = false
    onWifiEnabledChanged: if (!wifiEnabled) joining = false
    Timer { id: joinTimeout; interval: 12000; onTriggered: root.joining = false }
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var bluetoothDevices: adapter ? adapter.devices.values.slice().sort((a,b) => Number(b.connected)-Number(a.connected) || Number(b.paired)-Number(a.paired) || a.name.localeCompare(b.name)) : []
    readonly property int bluetoothConnected: bluetoothDevices.filter(d => d.connected).length
    readonly property bool bluetoothOn: !!adapter && adapter.enabled
    readonly property string bluetoothIcon: !bluetoothOn ? "bluetooth-disabled" : bluetoothConnected ? "local/bluetooth-connected" : "bluetooth-active"
    // A device pairing, connecting or disconnecting.
    readonly property var bluetoothChanging: bluetoothDevices.find(d => d.pairing || d.state === BluetoothDeviceState.Connecting
        || d.state === BluetoothDeviceState.Disconnecting) || null
    readonly property bool bluetoothBusy: bluetoothOn && !!bluetoothChanging
    readonly property string bluetoothDetail: !adapter ? "Unavailable" : !adapter.enabled ? "Off"
        : bluetoothChanging ? (bluetoothChanging.pairing ? "Pairing…" : bluetoothChanging.state === BluetoothDeviceState.Connecting ? "Connecting…" : "Disconnecting…")
        : bluetoothConnected ? bluetoothDevices.filter(d => d.connected).map(d => (d.name || d.deviceName) + (d.batteryAvailable ? " · " + Math.round(d.battery * 100) + "%" : "")).join(", ") : "No devices"
    function setBluetooth(on: bool): void { if (adapter) adapter.enabled = on; }
    // A bluetooth device worth listing: anything paired, or a nearby device that announces a
    // name (anonymous BLE beacons only show their address and are left out).
    function listedDevice(d: var): bool { return d.paired || d.connected || (!!d.deviceName && d.deviceName.replace(/[-:]/g, "") !== d.address.replace(/[-:]/g, "")); }
    readonly property var bluetoothListed: bluetoothDevices.filter(d => listedDevice(d))
    // The Wi-Fi and Bluetooth panels ask for a scan / discovery while their lists are on screen; the
    // radio is released as soon as nobody asks, or when the radio or device goes away.
    property bool scanRequested: false
    property bool discoveryRequested: false
    readonly property var scanTarget: scanRequested && wifiEnabled ? wifi : null
    readonly property var discoveryTarget: discoveryRequested && adapter && adapter.enabled ? adapter : null
    property var scanDevice: null
    property var discoveryAdapter: null
    readonly property bool scanning: !!scanDevice && scanDevice.scannerEnabled
    readonly property bool discovering: !!discoveryAdapter && discoveryAdapter.discovering
    onScanTargetChanged: {
        if (scanDevice && scanDevice !== scanTarget) scanDevice.scannerEnabled = false;
        scanDevice = scanTarget;
        if (scanDevice) scanDevice.scannerEnabled = true;
    }
    onDiscoveryTargetChanged: {
        if (discoveryAdapter && discoveryAdapter !== discoveryTarget) discoveryAdapter.discovering = false;
        discoveryAdapter = discoveryTarget;
        if (discoveryAdapter) discoveryAdapter.discovering = true;
    }
    function stopDiscovery(): void { scanRequested = false; discoveryRequested = false; }
    // The panels' ↻: Wi-Fi asks NetworkManager for a scan now; Bluetooth starts its discovery
    // again. Each reads as busy for a few seconds, as long as results take to come in.
    property bool rescanning: false
    property bool rediscovering: false
    function rescanWifi(): void {
        if (rescanning || !wifiEnabled) return;
        rescanning = true; wifiRescan.running = true; rescanEnd.restart();
    }
    function rediscoverBluetooth(): void {
        if (rediscovering || !discoveryAdapter) return;
        rediscovering = true; discoveryAdapter.discovering = false; discoveryAgain.restart();
    }
    Process { id: wifiRescan; command: ["nmcli", "device", "wifi", "rescan"] }
    Timer { id: rescanEnd; interval: 3000; onTriggered: root.rescanning = false }
    Timer { id: discoveryAgain; interval: 300; onTriggered: { if (root.discoveryAdapter) root.discoveryAdapter.discovering = true; rediscoverEnd.restart(); } }
    Timer { id: rediscoverEnd; interval: 3000; onTriggered: root.rediscovering = false }
    Component.onDestruction: stopDiscovery()
}
