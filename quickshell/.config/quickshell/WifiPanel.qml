pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell.Networking

// The control centre's Wi-Fi panel: the networks nearby (scanned while it is open), a password for
// a new secured one (WifiJoin), Sign in on the row of a network behind a captive portal, and while
// Wi-Fi is in use its speed and Disconnect at the end. A click on the network in use opens its page
// in Settings (Network).
Column {
    id: root
    property Item keyScope: null
    readonly property color sheetTone: Theme.palette.toneConnectivity
    readonly property var forward: keyScope ? [keyScope] : []
    // The panel hands the sheet back: Sign in opens the browser, the network in use Settings.
    signal leave()
    spacing: Theme.gap
    // It looks for networks as it opens, the way ↻ does: until that scan ends the list is the one
    // NetworkManager kept from its last scan, which can be minutes old and name networks gone.
    Component.onCompleted: { Connectivity.scanWatchers++; Connectivity.rescanWifi(); }
    Component.onDestruction: Connectivity.scanWatchers--
    WifiJoin { id: join }
    // The network in use opens its page; any other is joined.
    function activate(network: var): void {
        if (!network.connected) { join.choose(network); return; }
        Connectivity.inUsePageRequested = true;
        Settings.open("network");
        root.leave();
    }
    ScrollView {
        id: networksScroll
        width: parent.width; height: Math.min(220, networks.implicitHeight)
        visible: networks.implicitHeight > 0
        clip: true; contentWidth: availableWidth
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        Column {
            id: networks
            width: networksScroll.availableWidth; spacing: 2
            Repeater {
                model: Connectivity.wifiEnabled ? Connectivity.networks : []
                delegate: NetworkRow {
                    required property var modelData
                    readonly property bool limited: modelData.connected && Connectivity.limited
                    keyScope: root.keyScope
                    name: modelData.name || "Hidden network"
                    symbol: Connectivity.signalIcon(modelData.signalStrength)
                    current: modelData.connected || modelData === join.asking
                    portal: modelData.connected && Connectivity.portal
                    busy: modelData.stateChanging
                    clickable: !portal && (modelData.connected || modelData.known || join.openNetwork(modelData) || join.canUsePassword(modelData))
                    leads: modelData.connected && !portal
                    detail: portal ? "" : modelData.connected ? (limited ? "No internet" : "")
                        : modelData.stateChanging ? "Connecting…" : modelData.known ? "Saved"
                        : join.openNetwork(modelData) ? "Open" : join.canUsePassword(modelData) ? "Secured" : "Not supported"
                    accessibleName: name + (modelData.connected ? " · connected · details" : detail ? " · " + detail : "")
                    onActivated: root.activate(modelData)
                    onSignIn: { Connectivity.signIn(); root.leave(); }
                }
            }
        }
    }
    UiText {
        width: parent.width; visible: Connectivity.wifiEnabled && !Connectivity.networks.length
        text: Connectivity.scanning ? "Looking for nearby networks…" : "No networks found nearby."
        wrapMode: Text.Wrap; role: "supporting"
    }
    // The form: a new network's password.
    Column {
        id: joinForm
        width: parent.width; spacing: Theme.gap; visible: !!join.asking
        onVisibleChanged: {
            if (visible) Qt.callLater(() => password.forceActiveFocus());
            else password.clear();
        }
        InputField {
            id: password
            width: parent.width
            echoMode: TextInput.Password
            placeholderText: join.asking ? "Password for " + join.asking.name : ""
            Keys.forwardTo: root.forward
            onAccepted: join.submit(text)
        }
        RowLayout {
            width: parent.width; spacing: Theme.gap
            ControlButton { text: "Cancel"; Layout.fillWidth: true; Keys.forwardTo: root.forward; onClicked: join.cancel() }
            ControlButton {
                text: "Connect"; Layout.fillWidth: true
                Keys.forwardTo: root.forward
                enabled: join.fits(join.asking, password.text)
                onClicked: join.submit(password.text)
            }
        }
    }
    // The panel's end while Wi-Fi is in use: its speed down and up, and Disconnect.
    RowLayout {
        width: parent.width; height: Theme.controlHeight + 4; spacing: 16
        visible: !!Connectivity.wifiActive
        Repeater {
            model: Connectivity.measured && !Connectivity.wired ? 2 : 0
            delegate: Row {
                id: rate
                required property int index
                Layout.leftMargin: index === 0 ? 10 : 0
                spacing: 5
                UiText { anchors.verticalCenter: parent.verticalCenter; text: rate.index === 0 ? "↓" : "↑"; role: "label"; strong: true; color: Theme.palette.toneConnectivity }
                UiText { anchors.verticalCenter: parent.verticalCenter; text: Metrics.rate(rate.index === 0 ? Connectivity.download : Connectivity.upload); role: "label"; numeric: true; color: Theme.palette.bright }
            }
        }
        Item { Layout.fillWidth: true }
        TonalButton {
            label: "Disconnect"
            symbol: "local/wifi-slash"
            tone: Theme.palette.toneConnectivity
            Keys.forwardTo: root.forward
            Accessible.name: "Disconnect " + (Connectivity.wifiActive ? Connectivity.wifiActive.name : "")
            onClicked: if (Connectivity.wifiActive) Connectivity.wifiActive.disconnect()
        }
    }
    UiText { width: parent.width; text: join.error; visible: text.length > 0; color: Theme.palette.warning; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight }
}
