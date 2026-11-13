pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Performance profiles, changed through a root helper this repo does not ship (it drives one
// laptop's fan curves). Without the kernel's platform profile or a helper that sudo lets this
// user run, `available` is false and the battery sheet leaves the profiles out.
Singleton {
    id: root
    readonly property string helper: "/usr/local/bin/fan-profile"
    property var choices: []
    property var permissions: ({})
    readonly property bool available: choices.length > 0 && Object.keys(permissions).some(k => permissions[k] === true)
    property var status: ({valid:false, profile:"", mode:"unknown", cpu:"n/a", gpu:"n/a"})
    property string error: ""
    property int viewers: 0
    readonly property bool busy: apply.running
    // The choice shows at once: while it applies, the selection is the requested profile, and
    // a status read that began before the change finished is dropped, so it never jumps back.
    property string pending: ""
    property int applied: 0
    property bool rereadQueued: false
    readonly property string actual: !status.valid || status.mode === "mixed" ? "" : status.mode === "custom" ? "turbo" : status.profile
    readonly property string selected: busy && pending ? pending : actual
    readonly property string description: !status.valid ? "Cooling state unavailable" : status.mode === "custom" ? "Custom Turbo fan curves"
        : status.mode === "mixed" ? "Mixed fan-curve state" : status.profile.charAt(0).toUpperCase() + status.profile.slice(1) + " · factory fan curves"
    function supported(key: string): bool {
        return status.valid && status.mode !== "unknown" && permissions[key] === true
            && (key === "turbo" ? choices.includes("performance") : choices.includes(key));
    }
    function acquire(): void { viewers++; refresh(); }
    function release(): void { viewers = Math.max(0, viewers - 1); }
    function refresh(): void {
        choicesFile.reload();
        if (readStatus.running) { rereadQueued = true; return; }
        readStatus.generation = applied; readStatus.running = true;
    }
    function setProfile(key: string): void {
        if (busy || !["quiet", "balanced", "performance", "turbo"].includes(key) || !supported(key)) return;
        error = ""; pending = key;
        // Exact accepted command, without a timeout that could interrupt a curve write.
        apply.command = ["/usr/bin/sudo", "-n", helper, key];
        apply.running = true;
    }
    FileView {
        id: choicesFile
        path: "/sys/firmware/acpi/platform_profile_choices"
        printErrors: false
        onLoaded: root.choices = text().trim().split(/\s+/).filter(x => ["quiet", "balanced", "performance"].includes(x))
        onLoadFailed: root.choices = []
    }
    Variants {
        model: ["quiet", "balanced", "performance", "turbo"]
        delegate: Process {
            required property string modelData
            command: ["/usr/bin/sudo", "-n", "-l", root.helper, modelData]
            running: true
            stdout: StdioCollector {}
            stderr: StdioCollector {}
            onExited: code => {
                const next = Object.assign({}, root.permissions);
                next[modelData] = code === 0;
                root.permissions = next;
            }
        }
    }
    Process {
        id: readStatus
        property int generation: 0
        command: ["/usr/bin/timeout", "3s", root.helper, "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (readStatus.generation !== root.applied) return;
                function field(name) { const m = text.match(new RegExp("^" + name + ": (.+)$", "m")); return m ? m[1].trim() : ""; }
                const profile = field("Platform profile"), mode = field("Fan mode");
                root.status = {valid: ["quiet", "balanced", "performance"].includes(profile) && ["factory", "custom", "mixed"].includes(mode),
                    profile:profile, mode:mode, cpu:field("CPU fan") || "n/a", gpu:field("GPU fan") || "n/a"};
            }
        }
        stderr: StdioCollector {}
        onExited: code => {
            if (code !== 0 && readStatus.generation === root.applied) root.status = {valid:false,profile:"",mode:"unknown",cpu:"n/a",gpu:"n/a"};
            if (root.rereadQueued || readStatus.generation !== root.applied) { root.rereadQueued = false; Qt.callLater(root.refresh); }
        }
    }
    // No polling mid-change: the fan curves pass through a mixed state while they are written.
    Timer { interval: 3000; running: root.viewers > 0 && !root.busy; repeat: true; onTriggered: root.refresh() }
    Process {
        id: apply
        stdout: StdioCollector {}
        stderr: StdioCollector { id: applyError }
        onExited: code => {
            root.error = code === 0 ? "" : "Profile change failed. " + applyError.text.trim().slice(0, 240);
            // Assume the requested state until the next read confirms it; on failure, show the real one.
            if (code === 0 && root.pending) {
                const turbo = root.pending === "turbo";
                root.status = Object.assign({}, root.status, {valid: true, profile: turbo ? "performance" : root.pending, mode: turbo ? "custom" : "factory"});
            }
            root.pending = ""; root.applied++;
            root.refresh();
        }
    }
}
