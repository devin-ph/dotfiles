pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The saved networks (GLOSSARY: Saved network) for Settings' Network page: each Wi-Fi network
// ever joined and the wired one, with what the page changes about them. Read and written by
// scripts/network.py through libnm; it runs while the page holds `watchers` and sends the whole
// list again on every change. `loaded` once it has, so far; once it stops the list is dropped, so
// a page never shows networks as they were (ADR-0009).
Singleton {
    id: root
    property int watchers: 0
    property var all: []
    property bool loaded: false
    readonly property var wifi: all.filter(n => n.type === "wifi")
    readonly property var wired: all.filter(n => n.type === "wired")
    function find(uuid: string): var { return all.find(n => n.uuid === uuid) || null; }

    // DNS: the network's own (automatic), or servers typed in its place (manual), IPv4 and IPv6
    // apart; none at all is automatic again.
    function manualDns(network: var): bool { return !!network && (network.dns.v4.length > 0 || network.dns.v6.length > 0); }
    function setDns(uuid: string, v4: var, v6: var, done: var): void { send({op: "dns", uuid: uuid, v4: v4, v6: v6}, done); }
    function setAutoconnect(uuid: string, on: bool, done: var): void { send({op: "autoconnect", uuid: uuid, on: on}, done); }
    // Each family fixed, {address: "a/prefix", gateway, dns: [...]}, or null for automatic.
    function setIp(uuid: string, v4: var, v6: var, done: var): void { send({op: "ip", uuid: uuid, v4: v4, v6: v6}, done); }
    function forget(uuid: string, done: var): void { send({op: "forget", uuid: uuid}, done); }
    function disconnect(uuid: string, done: var): void { send({op: "disconnect", uuid: uuid}, done); }

    property var waiting: ({})
    property int serial: 0
    // done(ok, error) once the helper answers. The caller may be gone by then (a row removed by
    // the same change, the window closed): an answer to it is dropped.
    function send(command: var, done: var): void {
        if (!helper.running) { if (done) done(false, "The network helper is not running"); return; }
        const id = ++serial;
        waiting[id] = done || null;
        command.id = id;
        helper.write(JSON.stringify(command) + "\n");
    }
    function answer(done: var, ok: bool, error: string): void {
        try { if (done) done(ok, error); } catch (e) {}
    }
    function accept(line: string): void {
        let message;
        try { message = JSON.parse(line); } catch (e) { return; }
        if (message.networks) { all = message.networks; loaded = true; return; }
        const done = waiting[message.reply];
        delete waiting[message.reply];
        answer(done, message.ok, message.error || "");
    }
    Process {
        id: helper
        running: root.watchers > 0
        command: ["python3", Quickshell.shellPath("scripts/network.py")]
        stdinEnabled: true
        stdout: SplitParser { onRead: line => root.accept(line) }
        stderr: SplitParser { onRead: line => console.warn("network.py:", line) }
        onRunningChanged: if (!running) {
            root.all = []; root.loaded = false;
            const left = root.waiting;
            root.waiting = {};
            for (const id in left) root.answer(left[id], false, "The network helper stopped");
        }
    }
}
