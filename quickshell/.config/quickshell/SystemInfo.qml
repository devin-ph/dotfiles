pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Settings' About page reads hardware and system details through this singleton: hardware from
// `scripts/hardware-metrics.py about` (sysfs and udev only, so a sleeping dGPU stays asleep),
// uptime straight from /proc/uptime. Nothing is written or stored.
// The `about` IPC target: inspect, refresh.
Singleton {
    id: root
    property bool loaded: false
    property string device: ""
    property string cpu: ""
    property var gpus: []
    property string memory: ""
    property string disk: ""
    property string os: ""
    property string kernel: ""
    property string hyprland: ""
    property string uptime: ""

    readonly property string provider: Quickshell.shellPath("scripts/hardware-metrics.py")

    function refresh(): void {
        uptimeFile.reload();
        if (!reader.running) reader.running = true;
    }

    function refreshUptime(): void { uptimeFile.reload(); }

    function summary(): string {
        const lines = [];
        function add(label, value) { if (value && value.length) lines.push(label + ": " + value); }
        add("Device", device);
        add("Processor", cpu);
        if (gpus && gpus.length) add("Graphics", gpus.join(", "));
        add("Memory", memory);
        add("Disk", disk);
        add("OS", os);
        add("Kernel", kernel);
        add("Hyprland", hyprland);
        add("Uptime", uptime);
        return lines.join("\n");
    }

    function copy(done: var): void {
        const text = summary();
        if (!text.length) { if (done) done(false); return; }
        jobComponent.createObject(root, {
            command: ["sh", "-c", 'printf %s "$1" | wl-copy >/dev/null 2>&1', "_", text],
            done: code => { if (done) done(code === 0); },
            running: true
        });
    }

    Component { id: jobComponent; Job {} }

    FileView {
        id: uptimeFile
        path: "/proc/uptime"
        onLoaded: {
            const seconds = Number(text().split(/\s+/)[0]);
            if (!isFinite(seconds) || seconds < 0) { root.uptime = ""; return; }
            const minutes = Math.floor(seconds / 60), hours = Math.floor(minutes / 60), days = Math.floor(hours / 24);
            root.uptime = (days ? days + " d " : "") + (hours % 24 ? hours % 24 + " h " : "") + (minutes % 60) + " min";
        }
        onLoadFailed: root.uptime = ""
    }

    Process {
        id: reader
        command: ["/usr/bin/timeout", "3s", "/usr/bin/python3", root.provider, "about"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(text);
                    root.device = String(data.device || "");
                    root.cpu = String(data.cpu || "");
                    root.gpus = Array.isArray(data.gpus) ? data.gpus.map(g => String(g)).filter(g => g.length) : [];
                    root.memory = String(data.memory || "");
                    root.disk = String(data.disk || "");
                    root.os = String(data.os || "");
                    root.kernel = String(data.kernel || "");
                    root.hyprland = String(data.hyprland || "");
                    root.loaded = true;
                } catch (e) {}
            }
        }
    }

    IpcHandler {
        target: "about"
        function refresh(): void { root.refresh(); }
        function inspect(): string {
            return JSON.stringify({
                loaded: root.loaded, device: root.device, cpu: root.cpu, gpus: root.gpus,
                memory: root.memory, disk: root.disk, os: root.os, kernel: root.kernel,
                hyprland: root.hyprland, uptime: root.uptime
            });
        }
    }
}
