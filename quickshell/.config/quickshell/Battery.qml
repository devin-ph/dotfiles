pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

Singleton {
    id: root
    property var device: UPower.displayDevice
    // The physical battery (the display device is UPower's summary): how much of its design
    // capacity it still holds, in percent, or -1 when the firmware does not say.
    readonly property var cell: UPower.devices.values.find(d => d.isLaptopBattery && d.ready) || null
    readonly property real health: cell && cell.healthSupported ? cell.healthPercentage : -1
    // What it holds when full now, and what it held new, in Wh (0 when unknown).
    readonly property real capacity: cell ? cell.energyCapacity : 0
    readonly property real designCapacity: capacity > 0 && health > 0 ? capacity * 100 / health : 0
    // Who made it, its model and its chemistry, as its driver names them ("ASUS A32-K55 · Li-ion").
    readonly property string model: [[maker.text().trim(), cell ? cell.model : ""].filter(t => t).join(" "), chemistry.text().trim()]
        .filter(t => t).join(" · ")
    FileView { id: maker; path: root.cell ? "/sys/class/power_supply/" + root.cell.nativePath + "/manufacturer" : ""; printErrors: false }
    FileView { id: chemistry; path: root.cell ? "/sys/class/power_supply/" + root.cell.nativePath + "/technology" : ""; printErrors: false }
    readonly property bool available: !!device && device.ready && device.isPresent
        && device.isLaptopBattery && isFinite(device.percentage) && device.percentage >= 0 && device.percentage <= 1
    readonly property real percent: available ? device.percentage * 100 : 0
    readonly property int state: available ? device.state : UPowerDeviceState.Unknown
    // Low only while it runs on the battery: on the charger a low charge is on its way up.
    readonly property bool plugged: available && state !== UPowerDeviceState.Discharging && state !== UPowerDeviceState.Empty
    readonly property string severity: !available ? "unavailable" : plugged ? "normal"
        : Math.round(percent) <= 10 ? "critical" : Math.round(percent) <= 20 ? "warning" : "normal"
    // What it draws or takes now, in watts.
    readonly property real power: available ? Math.abs(device.changeRate) : 0
    readonly property bool low: severity === "critical" || severity === "warning"
    readonly property color ink: severity === "critical" ? Theme.palette.critical : severity === "warning" ? Theme.palette.warning : Theme.palette.text
    // The battery's colour on the bar and in the control centre: its tone, or its severity.
    readonly property color tone: low ? ink : Theme.palette.toneBattery
    readonly property string value: available ? Math.round(percent) + "%" : "n/a"
    readonly property string status: !available ? "Battery unavailable" : state === UPowerDeviceState.FullyCharged ? "Fully charged"
        : state === UPowerDeviceState.Charging ? "Charging" : state === UPowerDeviceState.Discharging ? "Discharging"
        : state === UPowerDeviceState.PendingCharge ? (held ? "Held at " + heldAt + "%" : "Not charging") : state === UPowerDeviceState.PendingDischarge ? "Waiting to discharge"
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
            + (state === UPowerDeviceState.Charging ? (limitOn ? "until " + limit + "%" : "until full") : "left");
    }

    // Charge limit: off by default, so the battery charges to 100%; on, it stops at
    // `chargeLimit`. The switches in the Battery panel and on the Power page set it, and the choice
    // is saved (statePath charge.json) and applied each time the UI host starts, because the
    // firmware forgets the limit at every boot; the system config's udev rule only lets the wheel
    // group write it. Without a writable limit (another machine, or no system config) the switches
    // stay hidden.
    readonly property int chargeLimit: 80
    property string limitPath: ""
    property int limit: 0
    readonly property bool limitAvailable: limitPath.length > 0
    // The limit in force, as the battery reports it.
    readonly property bool limitOn: limitAvailable && limit > 0 && limit < 100
    // The saved choice: null until the file has been read.
    property var limitWanted: null
    function setLimitOn(on: bool): void {
        limitWanted = on;
        saved.setText(JSON.stringify({limit: on}) + "\n");
        applyLimit();
    }
    // Why the last write did not take, said on the Power page.
    property string limitError: ""
    property int writing: 0
    function applyLimit(): void {
        if (!limitAvailable || limitWanted === null || writer.running) return;
        const want = limitWanted ? chargeLimit : 100;
        if (limit === want) { limitError = ""; return; }
        writing = want;
        writer.command = ["sh", "-c", 'printf %s "$2" > "$1"; cat "$1"', "sh", limitPath, String(want)];
        writer.running = true;
    }
    // A switch flipped while the last write ran is applied now; a limit the battery refused is not
    // written again until the switch asks again.
    function written(): void {
        limitError = limit === writing ? "" : "The battery did not take the charge limit";
        if ((limitWanted ? chargeLimit : 100) !== writing) applyLimit();
    }
    FileView {
        id: saved
        path: Quickshell.statePath("charge.json")
        blockLoading: true
        printErrors: false
        atomicWrites: true
        onLoaded: { try { root.limitWanted = JSON.parse(text()).limit === true; } catch (e) { root.limitWanted = false; } root.applyLimit(); }
        onLoadFailed: { root.limitWanted = false; root.applyLimit(); }
    }
    // On the charger but stopped at the charge limit, as it should: not a fault.
    readonly property bool held: available && state === UPowerDeviceState.PendingCharge && limitAvailable && limit > 0 && limit < 100
        && Math.round(percent) >= limit - 2
    // Where it is held: the limit, or the charge it had when the limit was turned on above it (the
    // firmware stops charging there; it does not drain the battery down to the limit).
    readonly property int heldAt: Math.round(percent) > limit + 2 ? Math.round(percent) : limit
    // Where charging stops: the charge limit while it is on, else full.
    readonly property int target: limitOn ? limit : 100
    // The badge on the battery's glyph: a bolt while charging, a heart while held at the charge
    // limit, a plug when full on the charger; none on battery.
    readonly property string mark: !available ? "" : state === UPowerDeviceState.Charging ? "charging" : held ? "held"
        : state === UPowerDeviceState.FullyCharged || state === UPowerDeviceState.PendingCharge && Math.round(percent) >= 99 ? "full" : ""

    // Low battery notifications at 20%, 10% and 5% on battery (UPower shuts the machine down below
    // that): one notification, replaced as the charge falls, closed once the charger is in. What
    // was said survives a reload of the config, so a reload does not say it again.
    readonly property var warnAt: [20, 10, 5]
    readonly property int warning: available && !plugged ? warnAt.filter(w => Math.round(percent) <= w).pop() || 0 : 0
    onWarningChanged: {
        if (!warning) {
            if (warned.id) Quickshell.execDetached(["gdbus", "call", "--session", "--dest", "org.freedesktop.Notifications", "--object-path",
                "/org/freedesktop/Notifications", "--method", "org.freedesktop.Notifications.CloseNotification", String(warned.id)]);
            warned.level = 0; warned.id = 0;
            return;
        }
        if (warned.level && warning >= warned.level) return;
        warned.level = warning;
        notifier.command = ["notify-send", "-a", "Battery", "-p", "-i", icon, "-u", warning <= 10 ? "critical" : "normal"]
            .concat(warned.id ? ["-r", String(warned.id)] : [])
            .concat(["Battery low", value + (estimate !== status ? " · " + estimate : "")]);
        notifier.running = true;
    }
    PersistentProperties {
        id: warned
        reloadableId: "q0-battery-warning"
        property int level: 0
        property int id: 0
    }
    Process {
        id: notifier
        stdout: StdioCollector { onStreamFinished: { const id = parseInt(text.trim()); if (id > 0) warned.id = id; } }
    }
    Process {
        id: reader
        // The laptop's own battery, as the system config's udev rule finds it: a power supply of
        // type Battery whose scope is not Device (a mouse's or a headset's).
        command: ["sh", "-c", 'for d in /sys/class/power_supply/*; do f="$d/charge_control_end_threshold"; ' +
            '[ -w "$f" ] && [ "$(cat "$d/type")" = Battery ] && [ "$(cat "$d/scope" 2>/dev/null)" != Device ] ' +
            '&& { echo "$f"; cat "$f"; exit 0; }; done; exit 1']
        running: true
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.trim().split("\n");
                if (lines.length !== 2) return;
                root.limitPath = lines[0];
                root.limit = Number(lines[1]) || 0;
                root.applyLimit();
            }
        }
    }
    Process {
        id: writer
        stdout: StdioCollector { onStreamFinished: { const value = Number(text.trim()); if (value > 0) root.limit = value; } }
        onExited: Qt.callLater(root.written)
    }
}
