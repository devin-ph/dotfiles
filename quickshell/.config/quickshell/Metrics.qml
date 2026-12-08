pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root
    property string cpu: "n/a"
    property string gpu: "n/a"
    property string memory: "n/a"
    property string disk: "n/a"
    property string cpuHint: "CPU data unavailable"
    property string gpuHint: "GPU data unavailable"
    property string memoryHint: "Memory data unavailable"
    property string diskHint: "Disk data unavailable"
    property string cpuSeverity: "normal"
    // Severity beyond the CPU provider's own class: load thresholds for the rest.
    function severityOf(value: string, warning: real, critical: real): string {
        const m = value.match(/^(\d+(?:\.\d+)?)%/);
        if (!m) return "normal";
        const v = Number(m[1]);
        return v >= critical ? "critical" : v >= warning ? "warning" : "normal";
    }
    // A GPU's busy share swings between samples; judge it by the last ~15 s instead.
    readonly property string gpuSeverity: {
        const recent = gpuHistory.slice(-3).filter(v => isFinite(v));
        return recent.length ? severityOf(Math.round(recent.reduce((a, b) => a + b, 0) / recent.length) + "%", 80, 95) : "normal";
    }
    readonly property string memorySeverity: severityOf(memory, 85, 95)
    readonly property string diskSeverity: severityOf(disk, 90, 98)
    function severityFor(key: string): string {
        return key === "CPU" ? cpuSeverity : key === "GPU" ? gpuSeverity : key === "MEM" ? memorySeverity : diskSeverity;
    }
    // Metric history for the system sheet's charts: the last two minutes of readings (0-100).
    readonly property int historySpan: 120000
    property var cpuHistory: []
    property var gpuHistory: []
    property var memoryHistory: []
    property var diskHistory: []
    function push(history: var, value: string, interval: int): var {
        const m = value.match(/^(\d+(?:\.\d+)?)%/);
        const next = history.concat([m ? Math.max(0, Math.min(100, Number(m[1]))) : NaN]);
        const keep = Math.ceil(historySpan / interval) + 1;
        return next.length > keep ? next.slice(next.length - keep) : next;
    }
    function historyFor(key: string): var {
        return key === "CPU" ? cpuHistory : key === "GPU" ? gpuHistory : key === "MEM" ? memoryHistory : diskHistory;
    }
    // Used fraction of the root filesystem, for the disk meter.
    property real diskFraction: -1
    // Disk throughput (bytes/s, all whole disks), sampled every 2 s from /proc/diskstats.
    property real diskRead: 0
    property real diskWrite: 0
    property var diskReadHistory: []
    property var diskWriteHistory: []
    property var diskTotals: null
    function rate(bytes: real): string {
        const units = ["B/s", "KB/s", "MB/s", "GB/s"];
        let v = bytes, i = 0;
        while (v >= 1000 && i < units.length - 1) { v /= 1000; i++; }
        return (v >= 100 || i === 0 ? Math.round(v) : v.toFixed(1)) + " " + units[i];
    }
    function pushRaw(history: var, value: real): var {
        const next = history.concat([value]);
        const keep = Math.ceil(historySpan / 2000) + 1;
        return next.length > keep ? next.slice(next.length - keep) : next;
    }
    // The device's model, the first line of the provider's details, without the vendor.
    function deviceName(hint: string, fallback: string): string {
        return hint.includes("\n") ? hint.split("\n")[0].replace(/^(\d+th Gen )?(AMD|NVIDIA|Intel)\s+/i, "") || fallback : fallback;
    }
    readonly property string cpuName: deviceName(cpuHint, "Processor")
    readonly property string gpuName: deviceName(gpuHint, "Graphics")
    // Short hover summaries: one line each, the things worth a glance.
    function field(text: string, pattern: var): string { const m = text.match(pattern); return m ? m[1] : ""; }
    readonly property string cpuBrief: {
        const t = field(cpuHint, /Temperature[^:]*:\s*([\d.]+)\s*°C/), f = field(cpuHint, /Frequency:\s*([\d.]+\s*GHz)/);
        return [cpuName, t ? Math.round(Number(t)) + "°C" : "", f].filter(x => x).join(" · ");
    }
    readonly property string gpuBrief: {
        const t = field(gpuHint, /Temperature[^:]*:\s*([\d.]+)\s*°C/);
        return [gpuName, t ? Math.round(Number(t)) + "°C" : ""].filter(x => x).join(" · ");
    }
    readonly property string memoryBrief: { const m = memoryHint.match(/RAM:\s*([\d.]+) GiB \/ ([\d.]+) GiB/); return m ? "Memory · " + m[1] + " of " + m[2] + " GiB" : "Memory"; }
    readonly property string diskBrief: { const m = diskHint.match(/Available:\s*([\d.]+ GiB)/); return m ? "Disk · " + m[1] + " free" : "Disk"; }
    function briefFor(key: string): string { return key === "CPU" ? cpuBrief : key === "GPU" ? gpuBrief : key === "MEM" ? memoryBrief : diskBrief; }
    FileView {
        id: diskstats
        path: "/proc/diskstats"
        onLoaded: {
            let read = 0, written = 0, ioMs = 0;
            for (const line of text().split("\n")) {
                const f = line.trim().split(/\s+/);
                if (f.length < 13 || !/^(nvme\d+n\d+|sd[a-z]+|vd[a-z]+|mmcblk\d+)$/.test(f[2])) continue;
                read += Number(f[5]) * 512;
                written += Number(f[9]) * 512;
                ioMs += Number(f[12]);
            }
            const now = Date.now(), last = root.diskTotals;
            if (last && now > last.at) {
                const elapsedMs = now - last.at;
                const seconds = elapsedMs / 1000;
                root.diskRead = Math.max(0, (read - last.read) / seconds);
                root.diskWrite = Math.max(0, (written - last.written) / seconds);
                root.diskReadHistory = root.pushRaw(root.diskReadHistory, root.diskRead);
                root.diskWriteHistory = root.pushRaw(root.diskWriteHistory, root.diskWrite);
                // Active I/O utilization % (Windows Task Manager "Active time" / iostat %util).
                const util = Math.max(0, Math.min(100, Math.round(100 * Math.max(0, ioMs - last.ioMs) / elapsedMs)));
                root.disk = util + "%";
                root.diskHistory = root.push(root.diskHistory, root.disk, 2000);
            } else if (root.disk === "n/a") {
                root.disk = "0%";
            }
            root.diskTotals = {at: now, read: read, written: written, ioMs: ioMs};
        }
    }
    Timer { interval: 2000; running: true; repeat: true; triggeredOnStart: true; onTriggered: diskstats.reload() }
    readonly property string provider: Quickshell.shellPath("scripts/hardware-metrics.py")
    function acceptCpu(line: string): void {
        try {
            const record = JSON.parse(line);
            const value = String(record.text).match(/^(\d+%|n\/a)/);
            cpu = value ? value[0] : "n/a";
            cpuHint = String(record.tooltip || "CPU data unavailable");
            cpuSeverity = ["warning", "critical"].includes(record.class) ? record.class : "normal";
            cpuHistory = push(cpuHistory, cpu, 2000);
        } catch (e) { cpu = "n/a"; cpuSeverity = "normal"; cpuHint = "CPU data unavailable"; }
    }
    function gib(bytes: real): string { return (bytes / 1073741824).toFixed(1) + " GiB"; }
    Process {
        id: cpuProcess
        command: ["/usr/bin/setpriv", "--pdeathsig", "TERM", "/usr/bin/python3", "-u", root.provider, "cpu"]
        running: true
        stdout: SplitParser { onRead: line => root.acceptCpu(line) }
        stderr: StdioCollector {}
        onExited: { root.cpu = "n/a"; root.cpuHint = "CPU provider unavailable"; root.cpuSeverity = "normal"; retryCpu.restart(); }
    }
    Timer { id: retryCpu; interval: 10000; onTriggered: cpuProcess.running = true }
    FileView {
        id: mem
        path: "/proc/meminfo"
        onLoaded: {
            const values = {};
            for (const line of text().split("\n")) {
                const m = line.match(/^(MemTotal|MemAvailable|SwapTotal|SwapFree):\s+(\d+)\s+kB$/);
                if (m) values[m[1]] = Number(m[2]) * 1024;
            }
            const total = values.MemTotal, available = values.MemAvailable;
            if (!(total > 0 && available >= 0 && available <= total)) { root.memory = "n/a"; root.memoryHint = "Memory data unavailable"; return; }
            const used = total - available;
            root.memory = Math.floor(100 * used / total) + "%";
            root.memoryHistory = root.push(root.memoryHistory, root.memory, 2000);
            const swapTotal = values.SwapTotal || 0, swapUsed = swapTotal - (values.SwapFree || 0);
            root.memoryHint = "RAM: " + root.gib(used) + " / " + root.gib(total) + "\nSwap: " + root.gib(swapUsed) + " / " + root.gib(swapTotal);
        }
        onLoadFailed: { root.memory = "n/a"; root.memoryHint = "Memory data unavailable"; }
    }
    Process {
        id: gpuProcess
        // Reports the dGPU while it is awake and in use, otherwise the iGPU; never wakes a sleeping dGPU.
        command: ["/usr/bin/timeout", "3s", "/usr/bin/python3", root.provider, "gpu"]
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const device = root.gpuHint.split("\n")[0];
                try { const record = JSON.parse(text); root.gpu = record.text || "n/a"; root.gpuHint = record.tooltip || "GPU data unavailable"; }
                catch (e) { root.gpu = "n/a"; root.gpuHint = "GPU data unavailable"; }
                // The chart follows one GPU: start over when the reported device switches.
                if (root.gpuHistory.length && root.gpuHint.split("\n")[0] !== device) root.gpuHistory = [];
                root.gpuHistory = root.push(root.gpuHistory, root.gpu, 5000);
            }
        }
        onExited: code => { if (code !== 0) { root.gpu = "n/a"; root.gpuHint = "GPU provider unavailable"; } }
    }
    Process {
        id: diskProcess
        command: ["/usr/bin/timeout", "3s", "/usr/bin/df", "-B1", "--output=size,used,avail", "/"]
        environment: ({LC_ALL: "C"})
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const row = text.trim().split("\n").pop().trim().split(/\s+/).map(Number);
                const total = row[0], used = row[1], available = row[2];
                if (row.length !== 3 || !row.every(Number.isFinite) || !(total > 0 && used >= 0 && used <= total && available >= 0)) {
                    root.diskHint = "Disk data unavailable"; return;
                }
                root.diskFraction = used / total;
                root.diskHint = "Disk /: " + root.gib(used) + " / " + root.gib(total) + "\nAvailable: " + root.gib(available);
            }
        }
        onExited: code => { if (code !== 0) { root.diskHint = "Disk data unavailable"; } }
    }
    Timer { interval: 2000; running: true; repeat: true; onTriggered: mem.reload() }
    Timer { interval: 5000; running: true; repeat: true; onTriggered: if (!gpuProcess.running) gpuProcess.running = true }
    Timer { interval: 60000; running: true; repeat: true; onTriggered: if (!diskProcess.running) diskProcess.running = true }
}
