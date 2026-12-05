#!/usr/bin/env python3
"""The saved networks for Settings' Network page, read from and written to NetworkManager.

Runs while the page is open. It prints one JSON line {"networks": [...]} at start and again
whenever a saved network, an active connection, a device's addresses or a Wi-Fi link change. A
network in use has `live`: its addresses, DNS and MAC address, and on Wi-Fi `wifi` (band, channel,
the link's rate in Mb/s). It answers
commands read as JSON lines on stdin with {"reply": id, "ok": bool, "error": str}:

  {"id", "op": "autoconnect", "uuid", "on"}
  {"id", "op": "dns", "uuid", "v4": [...], "v6": [...]}       both empty: the network's own DNS
  {"id", "op": "ip", "uuid", "v4": FAMILY, "v6": FAMILY}
      FAMILY {"address": "a/prefix", "gateway", "dns": [...]}: fixed, with its own DNS servers;
      null: automatic (DHCP, router advertisements), its DNS left as it is
  {"id", "op": "forget", "uuid"}
  {"id", "op": "disconnect", "uuid"}

A change to the addresses or DNS of a network in use is applied to it at once (Reapply).
Exits when stdin closes.
"""
import ipaddress
import json
import os
import socket
import sys

import gi

gi.require_version("NM", "1.0")
from gi.repository import GLib, NM  # noqa: E402

WIFI = NM.SETTING_WIRELESS_SETTING_NAME
WIRED = NM.SETTING_WIRED_SETTING_NAME

client = NM.Client.new(None)
loop = GLib.MainLoop()
pending_emit = None
watched = {}  # D-Bus path: (object, handler ids)


def out(obj):
    sys.stdout.write(json.dumps(obj) + "\n")
    sys.stdout.flush()


def reply(rid, ok=True, error=""):
    out({"reply": rid, "ok": ok, "error": error})


def message(err):
    text = getattr(err, "message", None) or str(err)
    return text.split(": ", 1)[-1] if text.startswith("GDBus.Error") else text


def addresses(config):
    if not config:
        return []
    return [f"{a.get_address()}/{a.get_prefix()}" for a in config.get_addresses()]


def fixed(s):
    """A family's addressing as saved: its method, and the first fixed address and gateway."""
    if not s:
        return {"method": "auto", "address": "", "gateway": ""}
    first = s.get_address(0) if s.get_num_addresses() else None
    return {"method": s.get_method() or "auto",
            "address": f"{first.get_address()}/{first.get_prefix()}" if first else "",
            "gateway": s.get_gateway() or ""}


def profile(conn, active):
    kind = conn.get_connection_type()
    s = conn.get_setting_connection()
    ip4 = conn.get_setting_ip4_config()
    ip6 = conn.get_setting_ip6_config()
    item = {
        "uuid": conn.get_uuid(),
        "name": conn.get_id(),
        "type": "wifi" if kind == WIFI else "wired",
        "autoconnect": s.get_autoconnect(),
        "timestamp": s.get_timestamp(),
        "ipv4": fixed(ip4),
        "ipv6": fixed(ip6),
        "dns": {"v4": [ip4.get_dns(i) for i in range(ip4.get_num_dns())] if ip4 else [],
                "v6": [ip6.get_dns(i) for i in range(ip6.get_num_dns())] if ip6 else []},
        "active": False, "live": None,
    }
    if kind == WIFI:
        w = conn.get_setting_wireless()
        ssid = w.get_ssid() if w else None
        item["ssid"] = NM.utils_ssid_to_utf8(ssid.get_data()) if ssid else conn.get_id()
    ac = active.get(item["uuid"])
    if ac:
        devices = ac.get_devices()
        dev = devices[0] if devices else None
        item["active"] = ac.get_state() == NM.ActiveConnectionState.ACTIVATED
        if dev:
            ip4c, ip6c = dev.get_ip4_config(), dev.get_ip6_config()
            item["live"] = {
                "ip4": addresses(ip4c),
                "gateway": (ip4c.get_gateway() or "") if ip4c else "",
                "gateway6": (ip6c.get_gateway() or "") if ip6c else "",
                "ip6": [a for a in addresses(ip6c) if not a.startswith("fe80:")] or addresses(ip6c),
                "dns": [*(ip4c.get_nameservers() if ip4c else []), *(ip6c.get_nameservers() if ip6c else [])],
                "hw": dev.get_hw_address() or "",
            }
            ap = dev.get_active_access_point() if isinstance(dev, NM.DeviceWifi) else None
            if ap:
                mhz = ap.get_frequency()
                item["live"]["wifi"] = {
                    "band": "2.4 GHz" if mhz < 3000 else "5 GHz" if mhz < 5925 else "6 GHz",
                    "channel": NM.utils_wifi_freq_to_channel(mhz),
                    "rate": dev.get_bitrate() // 1000,
                }
    return item


def emit():
    global pending_emit
    pending_emit = None
    active = {ac.get_uuid(): ac for ac in client.get_active_connections()}
    profiles = [profile(c, active) for c in client.get_connections()
                if c.get_connection_type() in (WIFI, WIRED)]
    profiles.sort(key=lambda p: (-int(p["active"]), -p["timestamp"], p["name"].lower()))
    out({"networks": profiles})
    return False


def changed(*_):
    global pending_emit
    if pending_emit is None:
        pending_emit = GLib.timeout_add(150, emit)


def watch(obj, *signals):
    if obj is None or obj.get_path() in watched:
        return
    watched[obj.get_path()] = (obj, [obj.connect(s, changed) for s in signals])


def watch_all(*_):
    current = {o.get_path() for o in [*client.get_connections(), *client.get_devices(), *client.get_active_connections()]}
    for path in [p for p in watched if p not in current]:
        obj, handlers = watched.pop(path)
        for h in handlers:
            obj.disconnect(h)
    for c in client.get_connections():
        watch(c, "changed")
    for d in client.get_devices():
        if isinstance(d, NM.DeviceWifi):
            watch(d, "state-changed", "notify::ip4-config", "notify::ip6-config", "notify::bitrate", "notify::active-access-point")
        else:
            watch(d, "state-changed", "notify::ip4-config", "notify::ip6-config")
    for ac in client.get_active_connections():
        watch(ac, "notify::state")
    changed()


def find(uuid):
    conn = client.get_connection_by_uuid(uuid or "")
    if conn is None:
        raise LookupError("No saved network")
    return conn


def device_of(conn):
    for ac in client.get_active_connections():
        if ac.get_uuid() == conn.get_uuid() and ac.get_devices():
            return ac.get_devices()[0]
    return None


def commit(conn, rid, reapply=True):
    """Saves the changed profile, then re-applies it to its device when it is in use."""
    def saved(c, res):
        try:
            c.commit_changes_finish(res)
        except GLib.Error as e:
            return reply(rid, False, message(e))
        dev = device_of(c) if reapply else None
        if dev is None:
            return reply(rid)
        dev.reapply_async(None, 0, 0, None, reapplied)

    def reapplied(dev, res):
        try:
            dev.reapply_finish(res)
            reply(rid)
        except GLib.Error as e:
            reply(rid, False, message(e))
    conn.commit_changes_async(True, None, saved)


def ip_setting(conn, family):
    s = conn.get_setting_ip4_config() if family == 4 else conn.get_setting_ip6_config()
    if s is None:
        s = NM.SettingIP4Config.new() if family == 4 else NM.SettingIP6Config.new()
        s.set_property(NM.SETTING_IP_CONFIG_METHOD, "auto")
        conn.add_setting(s)
    return s


def valid(family, address):
    try:
        return ipaddress.ip_address(address).version == family
    except ValueError:
        return False


def set_dns(conn, v4, v6):
    bad = [a for f, servers in ((4, v4), (6, v6)) for a in servers if not valid(f, a)]
    if bad:
        raise ValueError("Not an address: " + ", ".join(bad))
    for family, servers in ((4, v4), (6, v6)):
        s = ip_setting(conn, family)
        s.clear_dns()
        for server in servers:
            s.add_dns(server)
        # Chosen servers replace the network's own (the router may answer wrongly, ISP-blocked
        # names resolving to 127.0.0.1); none chosen: the network's own again.
        s.set_property(NM.SETTING_IP_CONFIG_IGNORE_AUTO_DNS, bool(v4 or v6))


def checked_family(family, spec):
    """A family's fixed addressing checked before anything is changed: (IPAddress, gateway, dns),
    or None for automatic."""
    if spec is None:
        return None
    address, gateway, dns = spec.get("address", ""), spec.get("gateway", ""), spec.get("dns") or []
    ip, _, prefix = address.partition("/")
    if not valid(family, ip) or not prefix.isdigit() or not 1 <= int(prefix) <= (32 if family == 4 else 128):
        raise ValueError("Not an address: " + address)
    bad = [a for a in ([gateway] if gateway else []) + dns if not valid(family, a)]
    if bad:
        raise ValueError("Not an address: " + ", ".join(bad))
    kind = socket.AF_INET if family == 4 else socket.AF_INET6
    return NM.IPAddress.new(kind, ip, int(prefix)), gateway, dns


def set_ip(conn, v4, v6):
    families = [(4, checked_family(4, v4)), (6, checked_family(6, v6))]
    for family, entry in families:
        s = ip_setting(conn, family)
        if entry:
            address, gateway, dns = entry
            s.clear_addresses()
            s.add_address(address)
            s.set_property(NM.SETTING_IP_CONFIG_METHOD, "manual")
            s.set_property(NM.SETTING_IP_CONFIG_GATEWAY, gateway or None)
            # A fixed address gets no DNS from the network: the servers typed in are its own.
            s.clear_dns()
            for server in dns:
                s.add_dns(server)
            s.set_property(NM.SETTING_IP_CONFIG_IGNORE_AUTO_DNS, True)
        elif s.get_method() == "manual":
            # Automatic again; a family turned off another way (disabled, link-local) is left so.
            s.clear_addresses()
            s.set_property(NM.SETTING_IP_CONFIG_METHOD, "auto")
            s.set_property(NM.SETTING_IP_CONFIG_GATEWAY, None)


def run(cmd):
    rid, op = cmd.get("id"), cmd.get("op")
    try:
        conn = find(cmd.get("uuid"))
        if op == "autoconnect":
            conn.get_setting_connection().set_property(NM.SETTING_CONNECTION_AUTOCONNECT, bool(cmd.get("on")))
            commit(conn, rid, reapply=False)
        elif op == "dns":
            set_dns(conn, cmd.get("v4") or [], cmd.get("v6") or [])
            commit(conn, rid)
        elif op == "ip":
            set_ip(conn, cmd.get("v4"), cmd.get("v6"))
            commit(conn, rid)
        elif op == "disconnect":
            ac = next((a for a in client.get_active_connections() if a.get_uuid() == conn.get_uuid()), None)
            if ac is None:
                return reply(rid)

            def deactivated(c, res):
                try:
                    c.deactivate_connection_finish(res)
                    reply(rid)
                except GLib.Error as e:
                    reply(rid, False, message(e))
            client.deactivate_connection_async(ac, None, deactivated)
        elif op == "forget":
            def deleted(c, res):
                try:
                    c.delete_finish(res)
                    reply(rid)
                except GLib.Error as e:
                    reply(rid, False, message(e))
            conn.delete_async(None, deleted)
        else:
            reply(rid, False, f"Unknown op {op}")
    except (LookupError, ValueError, TypeError, GLib.Error) as e:
        reply(rid, False, message(e))


buffer = b""


def read_stdin(fd, condition):
    global buffer
    chunk = os.read(fd, 65536) if condition & GLib.IO_IN else b""
    if not chunk:
        loop.quit()
        return False
    buffer += chunk
    *lines, buffer = buffer.split(b"\n")
    for line in lines:
        try:
            run(json.loads(line))
        except json.JSONDecodeError:
            pass
    return True


for signal in ("connection-added", "connection-removed", "active-connection-added",
               "active-connection-removed", "device-added", "device-removed"):
    client.connect(signal, watch_all)
watch_all()
GLib.io_add_watch(sys.stdin.fileno(), GLib.PRIORITY_DEFAULT, GLib.IOCondition.IN | GLib.IOCondition.HUP | GLib.IOCondition.ERR, read_stdin)
loop.run()
