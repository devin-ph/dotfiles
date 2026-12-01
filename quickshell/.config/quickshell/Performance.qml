pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// Performance profiles through power-profiles-daemon, which maps them onto the kernel's platform
// profile (and the firmware's fan curves with it) and lets the active session switch them through
// polkit: no root helper. Without the daemon running, `available` is false and the control centre
// leaves the profiles out.
Singleton {
    id: root
    property bool available: false
    // The profiles in the order the control centre and the launcher list them.
    readonly property var profiles: [
        {key: "power-saver", label: "Power saver", symbol: "local/leaf"}, {key: "balanced", label: "Balanced", symbol: "local/scales"},
        {key: "performance", label: "Performance", symbol: "local/gauge"}]
    readonly property string selected: !available ? ""
        : PowerProfiles.profile === PowerProfile.PowerSaver ? "power-saver"
        : PowerProfiles.profile === PowerProfile.Performance ? "performance" : "balanced"
    // Why the firmware holds performance back, if it does.
    readonly property string degraded: !available ? ""
        : PowerProfiles.degradationReason === PerformanceDegradationReason.LapDetected ? "Performance limited: the laptop is on a lap"
        : PowerProfiles.degradationReason === PerformanceDegradationReason.HighTemperature ? "Performance limited: running hot" : ""
    function supported(key: string): bool {
        return available && (key !== "performance" || PowerProfiles.hasPerformanceProfile);
    }
    // The profile set from here last, so the OSD can leave out a change the UI host made itself.
    property var lastSet: ({key: "", at: 0})
    function justSet(key: string): bool { return lastSet.key === key && Date.now() - lastSet.at < 3000; }
    // The profile a kernel platform profile name stands for, as power-profiles-daemon maps them.
    function keyFor(platformProfile: string): string {
        return ["low-power", "quiet", "cool"].includes(platformProfile) ? "power-saver"
            : ["performance", "balanced-performance"].includes(platformProfile) ? "performance"
            : platformProfile === "balanced" ? "balanced" : "";
    }
    function setProfile(key: string): void {
        if (!supported(key)) return;
        lastSet = {key: key, at: Date.now()};
        PowerProfiles.profile = key === "power-saver" ? PowerProfile.PowerSaver
            : key === "performance" ? PowerProfile.Performance : PowerProfile.Balanced;
    }
    // Checked at start and whenever the control centre opens, so a daemon started later shows up.
    function refresh(): void { if (!probe.running) probe.running = true; }
    Process {
        id: probe
        command: ["/usr/bin/systemctl", "is-active", "--quiet", "power-profiles-daemon.service"]
        running: true
        onExited: code => root.available = code === 0
    }
}
