pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Networking

// The page of the network in use (Settings › Network › its name), Wi-Fi or Ethernet, in cards:
// - its head: the signal (or the cable), its name and speed, Sign in behind a captive portal, and
//   Disconnect;
// - what it has: on Wi-Fi its security, band, channel, link speed and signal; its addresses,
//   router, DNS and MAC address;
// - what can be changed: whether it connects by itself, and as Windows has it, its IP assignment
//   and DNS server assignment (Automatic or Manual), each edited in a dialog with Save and Cancel
//   (IpSettingsDialog, DnsSettingsDialog), saved through SavedNetworks and applied to the
//   connection; a saved change shows a check on its row;
// - Forget this network (Wi-Fi only), asked twice.
// A failed change says why in its own card (in its dialog for IP and DNS).
Column {
    id: root
    required property string uuid
    property Item keyScope: null
    readonly property var network: SavedNetworks.find(uuid)
    readonly property bool wifi: !!network && network.type === "wifi"
    // Quickshell's side of it: the Wi-Fi network in use (signal, security), the wired port.
    readonly property var wifiInUse: wifi ? Connectivity.wifiActive : null
    readonly property var port: wifi ? null : Connectivity.devices.find(d => d.type === DeviceType.Wired) || null
    readonly property var live: network ? network.live : null
    // The connection the speed and a captive portal are about is this one.
    readonly property bool primary: wifi ? !Connectivity.wired : !!Connectivity.wired
    readonly property color tone: Theme.palette.toneConnectivity
    readonly property var securityNames: ({
        [WifiSecurityType.Open]: "Open", [WifiSecurityType.Owe]: "Enhanced Open",
        [WifiSecurityType.WpaPsk]: "WPA", [WifiSecurityType.Wpa2Psk]: "WPA2", [WifiSecurityType.Sae]: "WPA3",
        [WifiSecurityType.WpaEap]: "WPA Enterprise", [WifiSecurityType.Wpa2Eap]: "WPA2 Enterprise",
        [WifiSecurityType.Wpa3SuiteB192]: "WPA3 Enterprise", [WifiSecurityType.StaticWep]: "WEP",
        [WifiSecurityType.DynamicWep]: "WEP", [WifiSecurityType.Leap]: "LEAP"
    })
    readonly property var readings: [
        {label: "Security", value: wifiInUse ? securityNames[wifiInUse.security] || "" : ""},
        {label: "Band", value: live && live.wifi ? live.wifi.band : ""},
        {label: "Channel", value: live && live.wifi ? "" + live.wifi.channel : ""},
        {label: "Link speed", value: wifi ? (live && live.wifi ? Metrics.linkSpeed(live.wifi.rate) : "") : port ? Metrics.linkSpeed(port.linkSpeed) : ""},
        {label: "Signal", value: wifiInUse ? Math.round(wifiInUse.signalStrength * 100) + " %" : ""},
        {label: "IP address", value: live ? live.ip4.join(", ") : ""},
        {label: "Router", value: live ? live.gateway : ""},
        {label: "IPv6 address", value: live && live.ip6.length ? live.ip6[0] : ""},
        {label: "DNS", value: live ? live.dns.join(", ") : ""},
        {label: "MAC address", value: live ? live.hw : ""}
    ].filter(r => r.value.length)
    // As Windows shows them: Manual once either family has a fixed address, or DNS servers typed in.
    readonly property bool ipManual: !!network && (network.ipv4.method === "manual" || network.ipv6.method === "manual")
    readonly property bool dnsManual: SavedNetworks.manualDns(network) || !!network && network.ipv4.method === "manual"
    // Forget asked once: its button shows.
    property bool forgetAsked: false
    // The last change that failed, and the card it belongs to (head, auto, forget).
    property string error: ""
    property string errorAt: ""
    function apply(change: var, at: string): void {
        error = "";
        change((ok, message) => { if (!ok) { root.error = message; root.errorAt = at; } });
    }

    width: parent ? parent.width : 0
    spacing: 22
    // A click on the page's empty space leaves the field being typed in, as anywhere else would,
    // and takes Forget back.
    TapHandler { onTapped: { root.forgetAsked = false; if (root.keyScope) root.keyScope.forceActiveFocus(); } }

    // The head.
    SettingsCard {
        error: root.errorAt === "head" ? root.error : ""
        NetworkSummary {
            x: 12; width: parent.width - 24; height: 64
            disc: 40
            wifi: root.wifi
            strength: root.wifiInUse ? root.wifiInUse.signalStrength : 0
            name: root.network ? root.network.ssid || root.network.name : ""
            primary: root.primary
            TonalButton {
                label: "Disconnect"
                symbol: root.wifi ? "local/wifi-slash" : ""
                tone: root.tone
                Accessible.name: "Disconnect " + (root.network ? root.network.name : "")
                onClicked: root.apply(done => SavedNetworks.disconnect(root.uuid, done), "head")
            }
        }
    }

    // What it has.
    SettingsCard {
        visible: root.readings.length > 0
        Repeater {
            model: root.readings
            delegate: SettingsRow {
                id: reading
                required property var modelData
                required property int index
                divider: index > 0
                rowHeight: 38
                title: modelData.label
                titleColor: Theme.palette.muted
                UiText {
                    width: Math.min(implicitWidth, reading.width * .66)
                    horizontalAlignment: Text.AlignRight
                    text: reading.modelData.value
                    numeric: true; elide: Text.ElideMiddle
                }
            }
        }
    }

    SettingsCard {
        error: root.errorAt === "auto" ? root.error : ""
        SettingsRow {
            divider: false
            title: "Connect automatically"; titleColor: Theme.palette.bright
            ToggleSwitch {
                accent: root.tone
                checkable: false
                checked: !!root.network && root.network.autoconnect
                Accessible.name: "Connect automatically" + (checked ? " · on" : " · off")
                onClicked: root.apply(done => SavedNetworks.setAutoconnect(root.uuid, !checked, done), "auto")
            }
        }
    }

    SettingsCard {
        SettingsRow {
            id: ipRow
            divider: false; rowHeight: 48
            title: "IP assignment"; titleColor: Theme.palette.bright
            UiText { anchors.verticalCenter: parent.verticalCenter; text: root.ipManual ? "Manual" : "Automatic"; color: Theme.palette.muted }
            TonalButton {
                anchors.verticalCenter: parent.verticalCenter
                label: "Edit"; tone: Theme.palette.text
                Accessible.name: "Edit IP settings"
                onClicked: ipDialog.begin()
            }
        }
        SettingsRow {
            id: dnsRow
            rowHeight: 48
            title: "DNS server assignment"; titleColor: Theme.palette.bright
            UiText { anchors.verticalCenter: parent.verticalCenter; text: root.dnsManual ? "Manual" : "Automatic"; color: Theme.palette.muted }
            TonalButton {
                anchors.verticalCenter: parent.verticalCenter
                label: "Edit"; tone: Theme.palette.text
                Accessible.name: "Edit DNS settings"
                onClicked: dnsDialog.begin()
            }
        }
    }
    // Over the whole window, not the page.
    IpSettingsDialog {
        id: ipDialog
        parent: root.keyScope
        network: root.network
        onSaved: ipRow.confirm()
        onClosed: if (root.keyScope) root.keyScope.forceActiveFocus()
    }
    DnsSettingsDialog {
        id: dnsDialog
        parent: root.keyScope
        network: root.network
        onSaved: dnsRow.confirm()
        onClosed: if (root.keyScope) root.keyScope.forceActiveFocus()
    }

    SettingsCard {
        error: root.errorAt === "forget" ? root.error : ""
        visible: root.wifi
        SettingsRow {
            divider: false
            title: "Forget this network"; titleColor: Theme.palette.critical
            clickable: true
            selected: root.forgetAsked
            onClicked: root.forgetAsked = !root.forgetAsked
            TonalButton {
                visible: root.forgetAsked
                label: "Forget"
                tone: Theme.palette.critical
                Accessible.name: "Forget " + (root.network ? root.network.name : "")
                onClicked: { root.forgetAsked = false; root.apply(done => SavedNetworks.forget(root.uuid, done), "forget"); }
            }
        }
    }
}
