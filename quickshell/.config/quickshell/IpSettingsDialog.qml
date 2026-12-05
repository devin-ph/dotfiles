import QtQuick
import QtQuick.Layouts
import "Addresses.js" as Addresses

// Edit IP settings for the network in use, as Windows has it: Automatic, or Manual with IPv4 and
// IPv6 each switched on and typed in (its address, subnet mask or prefix length, gateway, and
// preferred and alternate DNS, since a fixed address gets none from the network); a family left
// off stays automatic. It opens (begin()) filled from what the network has saved, else from what
// is in use.
SettingsDialog {
    id: root
    property var network: null
    readonly property color sheetTone: Theme.palette.toneConnectivity
    property string mode: "auto"
    property bool v4On: true
    property bool v6On: false
    readonly property var v4Fields: [ip4, mask4, gateway4, preferred4, alternate4]
    readonly property var v6Fields: [ip6, prefix6, gateway6, preferred6, alternate6]
    title: "Edit IP settings"
    canSave: mode === "auto" || (v4On || v6On)
        && (!v4On || ip4.text.trim().length > 0 && mask4.text.trim().length > 0)
        && (!v6On || ip6.text.trim().length > 0 && prefix6.text.trim().length > 0)

    function begin(): void {
        const n = network, live = n ? n.live : null;
        if (!n) return;
        const fixed4 = n.ipv4.method === "manual", fixed6 = n.ipv6.method === "manual";
        mode = fixed4 || fixed6 ? "manual" : "auto";
        v4On = fixed4 || !fixed6;
        v6On = fixed6;
        const a4 = (fixed4 ? n.ipv4.address : live && live.ip4.length ? live.ip4[0] : "").split("/");
        ip4.set(a4[0] || "");
        mask4.set(a4[1] ? Addresses.maskOf(Number(a4[1])) : "");
        gateway4.set(fixed4 ? n.ipv4.gateway : live ? live.gateway : "");
        const dns4 = n.dns.v4.length ? n.dns.v4 : live ? live.dns.filter(s => Addresses.isIpv4(s)) : [];
        preferred4.set(dns4[0] || ""); alternate4.set(dns4[1] || "");
        // IPv6 starts from a global address in use; a link-local one (fe80::) cannot be fixed.
        const global6 = live ? live.ip6.filter(a => !/^fe80:/i.test(a)) : [];
        const a6 = (fixed6 ? n.ipv6.address : global6[0] || "").split("/");
        ip6.set(a6[0] || ""); prefix6.set(a6[1] || "");
        gateway6.set(fixed6 ? n.ipv6.gateway : live ? live.gateway6 : "");
        const dns6 = n.dns.v6.length ? n.dns.v6 : live ? live.dns.filter(s => s.includes(":") && !/^fe80:/i.test(s)) : [];
        preferred6.set(dns6[0] || ""); alternate6.set(dns6[1] || "");
        open();
    }
    function servers(preferred: var, alternate: var): var { return [preferred.text.trim(), alternate.text.trim()].filter(s => s.length); }
    onSave: {
        if (mode === "auto") { SavedNetworks.setIp(network.uuid, null, null, (ok, message) => root.done(ok, message)); return; }
        const fields = (v4On ? v4Fields : []).concat(v6On ? v6Fields : []);
        if (!fields.map(f => f.validate()).every(ok => ok)) { done(false, ""); return; }
        const v4 = v4On ? {address: ip4.text.trim() + "/" + Addresses.prefixOf(mask4.text), gateway: gateway4.text.trim(), dns: servers(preferred4, alternate4)} : null;
        const v6 = v6On ? {address: ip6.text.trim() + "/" + Addresses.prefix6Of(prefix6.text), gateway: gateway6.text.trim(), dns: servers(preferred6, alternate6)} : null;
        SavedNetworks.setIp(network.uuid, v4, v6, (ok, message) => root.done(ok, message));
    }

    SegmentedControl {
        width: parent.width
        model: [{key: "auto", label: "Automatic"}, {key: "manual", label: "Manual"}]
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
            DialogField { id: ip4; label: "IP address"; required: true; check: s => Addresses.isIpv4(s) }
            DialogField { id: mask4; label: "Subnet mask"; required: true; check: s => Addresses.prefixOf(s) >= 0 }
            DialogField { id: gateway4; label: "Gateway"; check: s => Addresses.isIpv4(s) }
            DialogField { id: preferred4; label: "Preferred DNS"; check: s => Addresses.isIpv4(s) }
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
            DialogField { id: ip6; label: "IP address"; required: true; check: s => Addresses.isIpv6(s) }
            DialogField { id: prefix6; label: "Subnet prefix length"; required: true; check: s => Addresses.prefix6Of(s) >= 0 }
            DialogField { id: gateway6; label: "Gateway"; check: s => Addresses.isIpv6(s) }
            DialogField { id: preferred6; label: "Preferred DNS"; check: s => Addresses.isIpv6(s) }
            DialogField { id: alternate6; label: "Alternate DNS"; check: s => Addresses.isIpv6(s) && s !== preferred6.text.trim() }
        }
    }
}
