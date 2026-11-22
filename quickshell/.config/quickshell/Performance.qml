pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// Performance profiles through power-profiles-daemon, which maps them onto the kernel's platform
// profile (and the firmware's fan curves with it) and lets the active session switch them through
// polkit: no root helper. Without the daemon running, `available` is false and the battery sheet
// leaves the profiles out.
Singleton {
    id: root
    property bool available: false
    // The profiles in the order the battery sheet and the launcher list them.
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
    function setProfile(key: string): void {
        if (!supported(key)) return;
        PowerProfiles.profile = key === "power-saver" ? PowerProfile.PowerSaver
            : key === "performance" ? PowerProfile.Performance : PowerProfile.Balanced;
    }
    // Checked at start and whenever the battery sheet opens, so a daemon started later shows up.
    function refresh(): void { if (!probe.running) probe.running = true; }
    Process {
        id: probe
        command: ["/usr/bin/systemctl", "is-active", "--quiet", "power-profiles-daemon.service"]
        running: true
        onExited: code => root.available = code === 0
    }
}
