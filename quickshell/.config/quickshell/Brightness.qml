pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    // The panel's backlight device depends on which GPU drives it (nvidia_0,
    // nvidia_wmi_ec_backlight, amdgpu_bl1, ...), so it is detected, not fixed.
    property string device: ""
    onDeviceChanged: refresh()
    readonly property string directory: "/sys/class/backlight/" + device + "/"
    property real actual: -1
    property real maximum: -1
    property string error: ""
    property int pending: -1
    readonly property bool available: maximum > 0 && actual >= 0 && actual <= maximum
    readonly property real percent: available ? actual / maximum * 100 : 0
    readonly property string value: available ? Math.round(percent) + "%" : "n/a"
    readonly property bool busy: write.running || queued.running || pending >= 0
    function refresh(): void { current.reload(); limit.reload(); }
    function setPercent(value: real): void {
        if (!available || !isFinite(value)) return;
        pending = Math.max(1, Math.min(maximum, Math.round(Math.max(1, Math.min(100, value)) / 100 * maximum)));
        // Throttle, not debounce: a drag writes every ~80 ms instead of waiting for it to stop.
        if (!queued.running) queued.start();
    }
    function step(delta: real): void {
        setPercent((pending >= 0 ? pending / maximum * 100 : percent) + delta);
    }
    function flush(): void {
        if (write.running || pending < 0) return;
        const target = pending;
        pending = -1;
        if (target === actual) return;
        write.command = ["/usr/bin/brightnessctl", "--device=" + device, "--min-value=1", "set", String(target)];
        write.running = true;
    }
    FileView {
        id: current
        path: root.directory + "actual_brightness"
        printErrors: false
        onLoaded: root.actual = /^\d+$/.test(text().trim()) ? Number(text().trim()) : -1
        onLoadFailed: root.actual = -1
    }
    FileView {
        id: limit
        path: root.directory + "max_brightness"
        printErrors: false
        onLoaded: root.maximum = /^\d+$/.test(text().trim()) ? Number(text().trim()) : -1
        onLoadFailed: root.maximum = -1
    }
    Process {
        id: detect
        command: ["/usr/bin/sh", "-c", "cd /sys/class/backlight && for d in *; do [ -r \"$d/type\" ] && echo \"$(cat \"$d/type\") $d\"; done"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                // The kernel's own preference when several interfaces exist.
                const order = ["firmware", "platform", "raw"];
                const found = text.trim().split("\n").map(line => line.split(" ")).filter(f => f.length === 2 && order.includes(f[0]));
                found.sort((x, y) => order.indexOf(x[0]) - order.indexOf(y[0]));
                root.device = found.length ? found[0][1] : "";
            }
        }
    }
    // Re-detects while no device answers, e.g. after the GPU mode changes.
    Timer { interval: 5000; running: true; repeat: true; onTriggered: { if (root.available) root.refresh(); else if (!detect.running) detect.running = true; } }
    Timer { id: queued; interval: 80; onTriggered: root.flush() }
    // One bounded follow-up after a write covers an in-flight read or delayed
    // backlight acknowledgement; it adds no continuous polling.
    Timer { id: settled; interval: 150; onTriggered: root.refresh() }
    Process {
        id: write
        stderr: StdioCollector {}
        onExited: (code, status) => {
            root.error = code === 0 ? "" : "Brightness change failed. Check device permissions.";
            root.refresh();
            settled.restart();
            if (root.pending >= 0) queued.restart();
        }
    }
}
