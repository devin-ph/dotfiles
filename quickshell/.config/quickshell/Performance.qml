pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// Performance profiles through power-profiles-daemon, which maps them onto the kernel's platform
// profile (and the firmware's fan curves with it) and lets the active session switch them through
// polkit: no root helper. Without the daemon running, `available` is false and the control centre
// and the Power page leave the profiles out.
Singleton {
    id: root
    property bool available: false
    // The profiles in the order the control centre lists them.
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
    // The profile for each power source, chosen on the Power page and saved (statePath
    // performance.json): applied at login and whenever the charger is plugged in or out, so a
    // change by hand (the Fn key, the control centre) lasts until then. On battery at `lowAt`% or
    // less, Power saver while `saverWhenLow`, once as the charge gets there.
    readonly property int lowAt: 20
    property string chargerProfile: "performance"
    property string batteryProfile: "balanced"
    property bool saverWhenLow: true
    readonly property bool low: UPower.onBattery && Battery.available && Math.round(Battery.percent) <= lowAt
    readonly property string due: UPower.onBattery ? (low && saverWhenLow ? "power-saver" : batteryProfile) : chargerProfile
    function follow(): void { if (available) setProfile(due); }
    // A choice changed on the Power page applies at once only where it is the one in force.
    function choose(name: string, value: var): void {
        const before = due;
        root[name] = value;
        saved.setText(JSON.stringify({charger: chargerProfile, battery: batteryProfile, saverWhenLow: saverWhenLow}) + "\n");
        if (due !== before) follow();
    }
    FileView {
        id: saved
        path: Quickshell.statePath("performance.json")
        blockLoading: true
        printErrors: false
        atomicWrites: true
        onLoaded: {
            try {
                const choice = JSON.parse(text());
                const known = key => root.profiles.some(p => p.key === key);
                if (known(choice.charger)) root.chargerProfile = choice.charger;
                if (known(choice.battery)) root.batteryProfile = choice.battery;
                if (typeof choice.saverWhenLow === "boolean") root.saverWhenLow = choice.saverWhenLow;
            } catch (e) {}
        }
    }
    Connections {
        target: UPower
        function onOnBatteryChanged(): void {
            if (!UPower.onBattery) session.saved = false;
            root.follow();
        }
    }
    onLowChanged: if (low && saverWhenLow && !session.saved) { session.saved = true; setProfile("power-saver"); }
    // Kept over a reload of the config, which is not a login and must not undo a change by hand.
    PersistentProperties {
        id: session
        reloadableId: "q0-performance"
        property bool followed: false
        // Power saver was put on for this time on battery.
        property bool saved: false
    }
    onAvailableChanged: if (available && !session.followed) { session.followed = true; follow(); }
    // Checked at start and whenever the control centre or the Power page opens, so a daemon started
    // later shows up.
    function refresh(): void { if (!probe.running) probe.running = true; }
    Process {
        id: probe
        command: ["/usr/bin/systemctl", "is-active", "--quiet", "power-profiles-daemon.service"]
        running: true
        onExited: code => root.available = code === 0
    }
}
