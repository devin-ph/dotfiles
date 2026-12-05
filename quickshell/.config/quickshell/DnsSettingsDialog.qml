import QtQuick
import QtQuick.Layouts
import "Addresses.js" as Addresses

// Edit DNS settings for the network in use, as Windows has it: Automatic (the network's own), or
// Manual with IPv4 and IPv6 each switched on and given a preferred and an alternate server. Manual
// replaces the network's own servers for both families (ADR-0009: a router may answer some names
// wrongly), so a family left off has none. A fixed IPv4 address gets no DNS from the network:
// Automatic is not offered then. It opens (begin()) filled from what the network has saved, else
// from what is in use.
SettingsDialog {
    id: root
    property var network: null
    readonly property color sheetTone: Theme.palette.toneConnectivity
    property string mode: "auto"
    property bool v4On: true
    property bool v6On: false
    readonly property bool fixedIpv4: !!network && network.ipv4.method === "manual"
    title: "Edit DNS settings"
    canSave: mode === "auto" ? !fixedIpv4
        : (v4On || v6On) && (!v4On || preferred4.text.trim().length > 0) && (!v6On || preferred6.text.trim().length > 0)

    function begin(): void {
        const n = network, live = n ? n.live : null;
        if (!n) return;
        const manual = SavedNetworks.manualDns(n);
        mode = manual || fixedIpv4 ? "manual" : "auto";
        v4On = n.dns.v4.length > 0 || !n.dns.v6.length;
        v6On = n.dns.v6.length > 0;
        const dns4 = n.dns.v4.length ? n.dns.v4 : live ? live.dns.filter(s => Addresses.isIpv4(s)) : [];
        preferred4.set(dns4[0] || ""); alternate4.set(dns4[1] || "");
        // The router's link-local IPv6 server (fe80::) is left out: it cannot be typed in.
        const dns6 = n.dns.v6.length ? n.dns.v6 : live ? live.dns.filter(s => s.includes(":") && !/^fe80:/i.test(s)) : [];
        preferred6.set(dns6[0] || ""); alternate6.set(dns6[1] || "");
        open();
    }
    function servers(preferred: var, alternate: var): var { return [preferred.text.trim(), alternate.text.trim()].filter(s => s.length); }
    onSave: {
        if (mode === "auto") { SavedNetworks.setDns(network.uuid, [], [], (ok, message) => root.done(ok, message)); return; }
        const fields = (v4On ? [preferred4, alternate4] : []).concat(v6On ? [preferred6, alternate6] : []);
        if (!fields.map(f => f.validate()).every(ok => ok)) { done(false, ""); return; }
        SavedNetworks.setDns(network.uuid, v4On ? servers(preferred4, alternate4) : [], v6On ? servers(preferred6, alternate6) : [], (ok, message) => root.done(ok, message));
    }

    SegmentedControl {
        width: parent.width
        model: [{key: "auto", label: "Automatic", enabled: !root.fixedIpv4}, {key: "manual", label: "Manual"}]
        current: root.mode
        onChosen: key => root.mode = key
    }
    Column {
        width: parent.width
        visible: root.mode === "manual"
        spacing: 12
        RowLayout {
            width: parent.width; height: 36
            UiText { Layout.fillWidth: true; text: "IPv4"; role: "label"; strong: true; color: Theme.palette.bright }
            ToggleSwitch {
                checkable: false; checked: root.v4On
                accent: Theme.palette.toneConnectivity
                Accessible.name: "IPv4" + (checked ? " · on" : " · off")
                onClicked: root.v4On = !root.v4On
            }
        }
        Column {
            width: parent.width
            visible: root.v4On
            spacing: 12
            DialogField { id: preferred4; label: "Preferred DNS"; required: true; check: s => Addresses.isIpv4(s) }
            DialogField { id: alternate4; label: "Alternate DNS"; check: s => Addresses.isIpv4(s) && s !== preferred4.text.trim() }
        }
        RowLayout {
            width: parent.width; height: 36
            UiText { Layout.fillWidth: true; text: "IPv6"; role: "label"; strong: true; color: Theme.palette.bright }
            ToggleSwitch {
                checkable: false; checked: root.v6On
                accent: Theme.palette.toneConnectivity
                Accessible.name: "IPv6" + (checked ? " · on" : " · off")
                onClicked: root.v6On = !root.v6On
            }
        }
        Column {
            width: parent.width
            visible: root.v6On
            spacing: 12
            DialogField { id: preferred6; label: "Preferred DNS"; required: true; check: s => Addresses.isIpv6(s) }
            DialogField { id: alternate6; label: "Alternate DNS"; check: s => Addresses.isIpv6(s) && s !== preferred6.text.trim() }
        }
    }
}
