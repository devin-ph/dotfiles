pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

Singleton {
    id: root
    property var device: UPower.displayDevice
    readonly property bool available: !!device && device.ready && device.isPresent
        && device.isLaptopBattery && isFinite(device.percentage) && device.percentage >= 0 && device.percentage <= 1
    readonly property real percent: available ? device.percentage * 100 : 0
    readonly property int state: available ? device.state : UPowerDeviceState.Unknown
    // Thresholds intentionally take precedence over charging and full colors.
    readonly property string severity: !available ? "unavailable" : Math.round(percent) <= 10 ? "critical" : Math.round(percent) <= 25 ? "warning" : "normal"
    readonly property color ink: severity === "critical" ? Theme.palette.critical : severity === "warning" ? Theme.palette.warning
        : state === UPowerDeviceState.Charging ? Theme.palette.charging : Theme.palette.text
    readonly property string value: available ? Math.round(percent) + "%" : "n/a"
    readonly property string status: !available ? "Battery unavailable" : state === UPowerDeviceState.FullyCharged ? "Fully charged"
        : state === UPowerDeviceState.Charging ? "Charging" : state === UPowerDeviceState.Discharging ? "Discharging"
        : state === UPowerDeviceState.PendingCharge ? "Not charging" : state === UPowerDeviceState.PendingDischarge ? "Waiting to discharge"
        : state === UPowerDeviceState.Empty ? "Empty" : "State unavailable"
    readonly property string icon: {
        if (!available) return "battery-missing";
        // Nearest ten, so 95 % reads full and 15 % low; a critical battery that is not
        // charging shows the warning glyph instead of an empty one.
        if (severity === "critical" && state !== UPowerDeviceState.Charging) return "battery-caution";
        const level = Math.max(0, Math.min(100, Math.round(percent / 10) * 10));
        const suffix = state === UPowerDeviceState.Charging ? (level === 100 ? "-charged" : "-charging")
            : state === UPowerDeviceState.FullyCharged || state === UPowerDeviceState.PendingCharge ? "-plugged-in" : "";
        return "battery-level-" + level + suffix;
    }
    readonly property string estimate: {
        if (!available) return "No estimate available";
        const seconds = state === UPowerDeviceState.Charging ? device.timeToFull : state === UPowerDeviceState.Discharging ? device.timeToEmpty : 0;
        if (!(seconds > 0) || !isFinite(seconds)) return status;
        const minutes = Math.max(1, Math.round(seconds / 60));
        return (minutes >= 60 ? Math.floor(minutes / 60) + " h " : "") + minutes % 60 + " min "
            + (state === UPowerDeviceState.Charging ? "until full" : "remaining");
    }

    // Full charge this time: the battery stops charging at `chargeLimit` (the system config's udev
    // rule sets it at every boot and lets the wheel group change it). The battery sheet's switch
    // and the launcher's command lift it to 100% until the charger is next unplugged; a UI host
    // that starts on battery with the limit lifted puts it back too. Without a writable limit
    // (another machine, or no system config) both stay hidden.
    readonly property int chargeLimit: 80
    property string limitPath: ""
    property int limit: 0
    readonly property bool limitAvailable: limitPath.length > 0
    readonly property bool fullCharge: limitAvailable && limit >= 100
    function setFullCharge(on: bool): void {
        if (!limitAvailable || writer.running) return;
        writer.command = ["sh", "-c", 'printf %s "$2" > "$1"; cat "$1"', "sh", limitPath, String(on ? 100 : chargeLimit)];
        writer.running = true;
    }
    Process {
        id: reader
        command: ["sh", "-c", 'for f in /sys/class/power_supply/BAT*/charge_control_end_threshold; do ' +
            '[ -w "$f" ] && { echo "$f"; cat "$f"; exit 0; }; done; exit 1']
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                if (lines.length !== 2) return;
                root.limitPath = lines[0];
                root.limit = Number(lines[1]) || 0;
                // Unplugged while the UI host was down (or reloading).
                if (UPower.onBattery && root.fullCharge) root.setFullCharge(false);
            }
        }
    }
    Process {
        id: writer
        stdout: StdioCollector { onStreamFinished: { const value = Number(text.trim()); if (value > 0) root.limit = value; } }
    }
    Connections {
        target: UPower
        function onOnBatteryChanged(): void { if (UPower.onBattery && root.fullCharge) root.setFullCharge(false); }
    }
}
