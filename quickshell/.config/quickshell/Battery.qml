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
        : state === UPowerDeviceState.PendingCharge ? (held ? "Held at " + limit + "%" : "Not charging") : state === UPowerDeviceState.PendingDischarge ? "Waiting to discharge"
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
    // `chargeLimit`. The Battery panel's switch and the launcher's command set it, and the choice
    // is saved (statePath charge.json) and applied each time the UI host starts, because the
    // firmware forgets the limit at every boot; the system config's udev rule only lets the wheel
    // group write it. Without a writable limit (another machine, or no system config) the switch
    // and the command stay hidden.
    readonly property int chargeLimit: 80
    property string limitPath: ""
    property int limit: 0
    readonly property bool limitAvailable: limitPath.length > 0
    // The limit in force, as the battery reports it.
    readonly property bool limitOn: limitAvailable && limit > 0 && limit < 100
    // The saved choice: null until the file has been read.
    property var limitWanted: null
    function setChargeLimit(on: bool): void {
        limitWanted = on;
        saved.setText(JSON.stringify({limit: on}) + "\n");
        applyLimit();
    }
    function applyLimit(): void {
        if (!limitAvailable || limitWanted === null || writer.running) return;
        const want = limitWanted ? chargeLimit : 100;
        if (limit === want) return;
        writer.command = ["sh", "-c", 'printf %s "$2" > "$1"; cat "$1"', "sh", limitPath, String(want)];
        writer.running = true;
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
    // Where charging stops: the charge limit while it is on, else full.
    readonly property int target: limitOn ? limit : 100
    // The badge on the battery's glyph: a bolt while charging, a heart while held at the charge
    // limit, a plug when full on the charger; none on battery.
    readonly property string mark: !available ? "" : state === UPowerDeviceState.Charging ? "charging" : held ? "held"
        : state === UPowerDeviceState.FullyCharged || state === UPowerDeviceState.PendingCharge && Math.round(percent) >= 99 ? "full" : ""

    // The charge over the last day, from UPower's own record (the Battery panel's chart): one
    // slot per 15 minutes, oldest first, NaN while the machine was off or asleep; and whether
    // it was on the charger in each slot.
    readonly property int historySpan: 86400
    readonly property int historyStep: 900
    readonly property int historySlots: historySpan / historyStep + 1
    property var history: []
    property var historyCharging: []
    property real historyEnd: 0
    function readHistory(): void { if (!historyReader.running) historyReader.running = true; }
    Process {
        id: historyReader
        command: ["sh", "-c", 'p=$(upower -e | grep -m 1 /battery_) && gdbus call --system --dest org.freedesktop.UPower '
            + '--object-path "$p" --method org.freedesktop.UPower.Device.GetHistory charge ' + root.historySpan * 2 + ' 400']
        stdout: StdioCollector { onStreamFinished: root.parseHistory(text) }
    }
    function parseHistory(text: string): void {
        // (time, value, state) records, newest first; state 0 marks a gap (shut down, asleep).
        // Two days are asked for, so the first slot knows the charge it started from.
        const records = [];
        const pattern = /\((?:uint32 )?(\d+), ([\d.]+), (?:uint32 )?(\d+)\)/g;
        for (let m = pattern.exec(text); m; m = pattern.exec(text)) records.push({t: Number(m[1]), v: Number(m[2]), s: Number(m[3])});
        records.sort((a, b) => a.t - b.t);
        const end = Date.now() / 1000, start = end - historySpan;
        const values = [], charging = [];
        let next = 0, last = null;
        for (let i = 0; i < historySlots; ++i) {
            const t = start + i * historyStep;
            while (next < records.length && records[next].t <= t) last = records[next++];
            const gap = !last || (last.s === 0 && last.v === 0);
            values.push(gap ? NaN : last.v);
            charging.push(!gap && [UPowerDeviceState.Charging, UPowerDeviceState.FullyCharged, UPowerDeviceState.PendingCharge].includes(last.s));
        }
        // The last slot is now: the charge as it reads this moment.
        if (available) {
            values[historySlots - 1] = percent;
            charging[historySlots - 1] = !UPower.onBattery;
        }
        history = values; historyCharging = charging; historyEnd = end;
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
                root.applyLimit();
            }
        }
    }
    Process {
        id: writer
        stdout: StdioCollector { onStreamFinished: { const value = Number(text.trim()); if (value > 0) root.limit = value; } }
        // A switch flipped while the last write ran is applied now.
        onExited: Qt.callLater(root.applyLimit)
    }
}
