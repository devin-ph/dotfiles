pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Networking
import Quickshell.Bluetooth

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
    // signalStrength is 0..1. Excellent shows three arcs, good two, ok and weak one.
    function signalIcon(strength: real): string { return "network-wireless-signal-" + (strength >= .7 ? "excellent" : strength >= .45 ? "good" : strength >= .2 ? "ok" : "weak"); }
    // Wi-Fi's own state (the connections sheet's Wi-Fi tile), and the connection in use (the bar).
    readonly property string wifiIcon: !available ? "network-error" : !wifiEnabled ? "network-wireless-disabled"
        : wifiActive ? signalIcon(wifiActive.signalStrength) : "network-wireless-offline"
    readonly property string icon: available && wired ? "devices/network-wired" : wifiIcon
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var bluetoothDevices: adapter ? adapter.devices.values.slice().sort((a,b) => Number(b.connected)-Number(a.connected) || Number(b.paired)-Number(a.paired) || a.name.localeCompare(b.name)) : []
    readonly property int bluetoothConnected: bluetoothDevices.filter(d => d.connected).length
    // A bluetooth device worth listing: anything paired, or a nearby device that announces a
    // name (anonymous BLE beacons only show their address and are left out).
    function listedDevice(d: var): bool { return d.paired || d.connected || (!!d.deviceName && d.deviceName.replace(/[-:]/g, "") !== d.address.replace(/[-:]/g, "")); }
    readonly property var bluetoothListed: bluetoothDevices.filter(d => listedDevice(d))
    // The connections sheet asks for a scan / discovery while its list is on screen; the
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
    Component.onDestruction: stopDiscovery()
}
