import QtQuick
import Quickshell.Networking

// Joining a Wi-Fi network, for the Wi-Fi panel and Settings' Network page.
// - choose(network): a saved or open one connects at once; a new one secured by a password asks
//   for it first (`asking`), and submit(password) connects with it.
// - A join that fails sets `error` about `failed`; a wrong or missing password asks again.
QtObject {
    id: root
    // The network being joined, the one whose password is wanted, the one the error is about.
    property var pending: null
    property var asking: null
    property var failed: null
    property string error: ""
    property bool pskTried: false
    function canUsePassword(network: var): bool { return !!network && [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(network.security); }
    function openNetwork(network: var): bool { return !!network && (network.security === WifiSecurityType.Open || network.security === WifiSecurityType.Owe); }
    // A password the network can take: WPA3 any up to 63 characters, WPA 8 to 63 or 64 hex digits.
    function fits(network: var, password: string): bool {
        if (!network) return false;
        if (network.security === WifiSecurityType.Sae) return password.length > 0 && password.length <= 63;
        return password.length >= 8 && password.length <= 63 || /^[0-9a-fA-F]{64}$/.test(password);
    }
    function choose(network: var): void {
        if (!Connectivity.networks.includes(network) || network.stateChanging) return;
        error = ""; failed = null;
        if (!network.known && canUsePassword(network)) { asking = network; pskTried = false; return; }
        if (!network.known && !openNetwork(network)) { asking = null; failed = network; error = "This network's security is not supported."; return; }
        pending = network; asking = null; pskTried = false;
        network.connect();
    }
    function submit(password: string): void {
        if (!asking || !fits(asking, password)) return;
        error = ""; failed = null;
        pending = asking; pskTried = true; asking = null;
        pending.connectWithPsk(password);
    }
    function cancel(): void { asking = null; error = ""; failed = null; }
    readonly property Connections watcher: Connections {
        target: root.pending
        function onConnectionFailed(reason): void {
            const auth = [ConnectionFailReason.NoSecrets, ConnectionFailReason.WifiClientFailed, ConnectionFailReason.WifiAuthTimeout].includes(reason);
            root.failed = root.pending;
            if (auth && root.canUsePassword(root.pending)) {
                root.error = root.pskTried || reason !== ConnectionFailReason.NoSecrets ? "Wrong password. Try again." : "Enter the network password.";
                root.asking = root.pending;
            } else root.error = "Connection failed · " + ConnectionFailReason.toString(reason);
        }
        function onConnectedChanged(): void {
            if (root.pending && root.pending.connected) { root.error = ""; root.failed = null; root.asking = null; }
        }
    }
}
