import QtQuick
import Quickshell.Bluetooth

// Pairing and connecting Bluetooth devices, for the Bluetooth panel and Settings' Bluetooth page.
// - choose(device): a nearby one pairs, is trusted (it may connect by itself from then on) and
//   connects; a paired one connects or disconnects; one pairing is cancelled.
// - setConnected(device, on): a paired one connects or disconnects, its trust left as it is.
// - A request that fails or does not finish sets `error` about `failed`.
// No pairing agent is registered, so BlueZ pairs without a code: a device that asks for a PIN or
// a code to type fails.
QtObject {
    id: root
    // The device being paired or connected, and what is asked of it ("pair", "connect").
    property var pending: null
    property string action: ""
    property bool desired: false
    property var failed: null
    property string error: ""
    // The adapter made pairable for the attempt, to put back as it was.
    property var madePairable: null
    function choose(device: var): void {
        if (!device) return;
        if (device.pairing) { device.cancelPair(); if (pending === device) finish(); return; }
        if (device.paired) setConnected(device, !device.connected);
        else pair(device);
    }
    function pair(device: var): void {
        // One pairing at a time: another one under way is cancelled.
        if (pending && pending !== device && pending.pairing) pending.cancelPair();
        begin(device, "pair", 40000);
        const adapter = Connectivity.adapter;
        if (adapter && !adapter.pairable) { adapter.pairable = true; madePairable = adapter; }
        device.pair();
    }
    function setConnected(device: var, on: bool): void {
        if (!device || Connectivity.bluetoothSwitching(device)) return;
        begin(device, "connect", 20000);
        desired = on;
        if (on) device.connect(); else device.disconnect();
    }
    function busyWith(device: var): bool { return !!device && pending === device; }
    function begin(device: var, what: string, limit: int): void {
        settle.stop();
        if (pending && pending !== device) releasePairable();
        error = ""; failed = null;
        pending = device; action = what;
        timeout.interval = limit; timeout.restart();
    }
    function fail(message: string): void { failed = pending; error = message; finish(); }
    function finish(): void {
        timeout.stop(); settle.stop();
        pending = null; action = "";
        releasePairable();
    }
    function releasePairable(): void {
        if (madePairable) madePairable.pairable = false;
        madePairable = null;
    }
    readonly property Connections watcher: Connections {
        target: root.pending
        function onPairedChanged(): void {
            const d = root.pending;
            if (!d || root.action !== "pair" || !d.paired) return;
            d.trusted = true;
            root.releasePairable();
            root.begin(d, "connect", 20000);
            root.desired = true;
            d.connect();
        }
        // Pairing or connecting ended without the result: give BlueZ a moment to report it before
        // calling it a failure.
        function onPairingChanged(): void { if (root.action === "pair" && !root.pending.pairing) settle.restart(); }
        function onStateChanged(): void {
            if (root.action === "connect" && root.desired && root.pending.state === BluetoothDeviceState.Disconnected) settle.restart();
        }
        function onConnectedChanged(): void {
            if (root.action === "connect" && root.pending.connected === root.desired) root.finish();
        }
    }
    readonly property Timer settle: Timer {
        interval: 1500
        onTriggered: {
            const d = root.pending;
            if (!d) return;
            if (root.action === "pair" && !d.paired && !d.pairing) root.fail("Pairing failed. Check that the device is in pairing mode; one that asks for a code cannot be paired here.");
            else if (root.action === "connect" && root.desired && !d.connected && d.state === BluetoothDeviceState.Disconnected) root.fail("Could not connect. Make sure the device is on and nearby.");
        }
    }
    readonly property Timer timeout: Timer {
        interval: 20000
        onTriggered: {
            if (root.pending && root.pending.pairing) root.pending.cancelPair();
            root.fail("The device did not answer. Check it and try again.");
        }
    }
    Component.onDestruction: finish()
}
