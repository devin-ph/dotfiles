pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Networking

// The control centre's Wi-Fi panel: the networks nearby (scanned while it shows), a password for
// a new secured one. A click on the network in use disconnects it; behind a captive portal its
// row offers Sign in. Its switch is in the panel's header, Wi-Fi settings… under it
// (RightSheet).
Column {
    id: root
    property Item keyScope: null
    readonly property color sheetTone: Theme.palette.toneConnectivity
    readonly property var forward: keyScope ? [keyScope] : []
    // The panel hands the sheet back: Sign in opens the browser.
    signal leave()
    property string error: ""
    property var pending: null
    property var passwordNetwork: null
    property bool pskTried: false
    spacing: Theme.gap
    // It looks for networks as it opens, the way ↻ does: until that scan ends the list is the one
    // NetworkManager kept from its last scan, which can be minutes old and name networks gone.
    Component.onCompleted: { Connectivity.scanRequested = true; Connectivity.rescanWifi(); }
    Component.onDestruction: Connectivity.scanRequested = false
    function canUsePassword(network: var): bool { return !!network && [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(network.security); }
    function openNetwork(network: var): bool { return !!network && (network.security === WifiSecurityType.Open || network.security === WifiSecurityType.Owe); }
    // A saved or open network connects straight away; a new secured one asks for its password
    // first. Enterprise (EAP) networks need a full profile, which only the settings tool makes.
    function connectNetwork(network: var): void {
        if (!Connectivity.networks.includes(network) || network.stateChanging) return;
        if (network.connected) { error = ""; network.disconnect(); return; }
        error = "";
        if (!network.known && canUsePassword(network)) { passwordNetwork = network; pskTried = false; return; }
        if (!network.known && !openNetwork(network)) { passwordNetwork = null; error = "This network needs an enterprise login. Use Wi-Fi settings…"; return; }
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
                delegate: Item {
                    id: network
                    required property var modelData
                    readonly property bool portal: modelData.connected && Connectivity.portal
                    width: parent.width; implicitHeight: 40
                    ActionRow {
                        id: row
                        anchors.fill: parent
                        Keys.forwardTo: root.forward
                        text: network.modelData.name || "Hidden network"
                        symbol: Connectivity.signalIcon(network.modelData.signalStrength)
                        selected: network.modelData.connected || network.modelData === root.passwordNetwork
                        // The network in use sits on the faint selection fill; touching it offers to disconnect.
                        ink: selected ? Theme.palette.bright : Theme.palette.text
                        accent: selected ? Theme.palette.selectionFill : Theme.toneFor(root)
                        enabled: !network.modelData.stateChanging
                        detail: network.portal ? "" : network.modelData.connected ? (row.hovered || row.visualFocus ? "Disconnect" : Connectivity.limited ? "No internet" : "")
                            : network.modelData.stateChanging ? "Connecting…" : network.modelData.known ? "Saved"
                            : root.openNetwork(network.modelData) ? "Open" : root.canUsePassword(network.modelData) ? "Secured" : "Enterprise"
                        rightPadding: network.portal ? signIn.width + 12 : padding
                        Accessible.name: text + (network.modelData.connected ? " · connected · disconnect" : detail ? " · " + detail : "")
                        opacity: enabled ? 1 : Theme.disabledOpacity
                        onClicked: root.connectNetwork(network.modelData)
                    }
                    // A captive portal: the network is joined but asks to sign in first.
                    ControlButton {
                        id: signIn
                        visible: network.portal
                        anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter
                        implicitHeight: 30; padding: 4; implicitWidth: 72
                        Keys.forwardTo: root.forward
                        text: "Sign in"; textRole: "label"; emphasized: true
                        ink: Theme.palette.warning; accent: Theme.palette.warning
                        Accessible.name: "Sign in to " + network.modelData.name
                        onClicked: { Connectivity.signIn(); root.leave(); }
                    }
                }
            }
        }
    }
    UiText {
        width: parent.width; visible: Connectivity.wifiEnabled && !Connectivity.networks.length
        text: Connectivity.scanning ? "Looking for nearby networks…" : "No networks found nearby."
        wrapMode: Text.Wrap; role: "supporting"
    }
    Column {
        width: parent.width; spacing: Theme.gap; visible: !!root.passwordNetwork
        onVisibleChanged: {
            if (visible) Qt.callLater(() => { if (root.passwordNetwork) password.forceActiveFocus(); });
            else password.clear();
        }
        TextField {
            id: password
            width: parent.width; implicitHeight: Theme.controlHeight
            echoMode: TextInput.Password; placeholderText: root.passwordNetwork ? "Password for " + root.passwordNetwork.name : ""; placeholderTextColor: Theme.palette.muted; selectByMouse: true
            font.family: Theme.uiFont; font.pixelSize: Theme.typeScale.body; color: Theme.palette.text
            selectionColor: Theme.palette.selectionFill; selectedTextColor: Theme.palette.onSelection
            background: Rectangle { radius: Theme.controlRadius; color: Theme.palette.cardRaised; border.width: 1; border.color: password.activeFocus ? Theme.palette.focus : Theme.palette.edge }
            onAccepted: passwordConnect.clicked()
        }
        RowLayout {
            width: parent.width; spacing: Theme.gap
            ControlButton { text: "Cancel"; Layout.fillWidth: true; Keys.forwardTo: root.forward; onClicked: { password.clear(); root.passwordNetwork = null; root.error = ""; } }
            ControlButton {
                id: passwordConnect; text: "Connect"; Layout.fillWidth: true
                Keys.forwardTo: root.forward
                enabled: !!root.passwordNetwork && (root.passwordNetwork.security === WifiSecurityType.Sae ? password.text.length > 0 && password.text.length <= 63 : (password.text.length >= 8 && password.text.length <= 63) || /^[0-9a-fA-F]{64}$/.test(password.text))
                onClicked: {
                    if (!enabled || !root.canUsePassword(root.passwordNetwork)) return;
                    root.pending = root.passwordNetwork; root.pskTried = true; root.pending.connectWithPsk(password.text); password.clear(); root.passwordNetwork = null; root.error = "";
                }
            }
        }
    }
    UiText { width: parent.width; text: root.error; visible: text.length > 0; color: Theme.palette.warning; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight }
}
