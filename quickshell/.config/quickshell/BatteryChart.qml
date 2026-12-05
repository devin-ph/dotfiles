pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Io
import Quickshell.Services.UPower

// The battery's charge over the last `span` seconds, from UPower's own record (it keeps a week):
// one slot per `step`, oldest first, the time on the charger shaded, the time beneath (every six
// hours over a day, each day's name over a week). Read as it appears and every few minutes while
// it shows. The Battery panel shows a day, the Power page a day or a week.
Column {
    id: root
    property int span: 86400
    property int step: 900
    property color tone: Theme.palette.toneBattery
    readonly property int slots: span / step + 1
    property var values: []
    property var charging: []
    property real end: 0
    spacing: 4
    visible: Battery.available && values.length > 1
    onSpanChanged: read()
    Component.onCompleted: read()
    // A read asked for while one runs (the span changed) follows it.
    property bool again: false
    function read(): void {
        if (reader.running) { again = true; return; }
        reader.command = ["sh", "-c", 'p=$(upower -e | grep -m 1 /battery_) && gdbus call --system --dest org.freedesktop.UPower '
            + '--object-path "$p" --method org.freedesktop.UPower.Device.GetHistory charge ' + (span + 86400) + ' 1000'];
        reader.running = true;
    }
    Timer { interval: 300000; repeat: true; running: root.visible; onTriggered: root.read() }
    Process {
        id: reader
        stdout: StdioCollector { onStreamFinished: root.parse(text) }
        onExited: if (root.again) { root.again = false; Qt.callLater(root.read); }
    }
    function parse(text: string): void {
        // (time, value, state) records, newest first; state 0 marks a gap (shut down, asleep).
        // A day more than shown is asked for, so the first slot knows the charge it started from.
        const records = [];
        const pattern = /\((?:uint32 )?(\d+), ([\d.]+), (?:uint32 )?(\d+)\)/g;
        for (let m = pattern.exec(text); m; m = pattern.exec(text)) records.push({t: Number(m[1]), v: Number(m[2]), s: Number(m[3])});
        records.sort((a, b) => a.t - b.t);
        const now = Date.now() / 1000, start = now - span;
        const nextValues = [], nextCharging = [];
        let next = 0, last = null;
        for (let i = 0; i < slots; ++i) {
            const t = start + i * step;
            while (next < records.length && records[next].t <= t) last = records[next++];
            const gap = !last || (last.s === 0 && last.v === 0);
            nextValues.push(gap ? NaN : last.v);
            nextCharging.push(!gap && [UPowerDeviceState.Charging, UPowerDeviceState.FullyCharged, UPowerDeviceState.PendingCharge].includes(last.s));
        }
        // The last slot is now: the charge as it reads this moment.
        if (Battery.available) {
            nextValues[slots - 1] = Battery.percent;
            nextCharging[slots - 1] = !UPower.onBattery;
        }
        values = nextValues; charging = nextCharging; end = now;
    }
    MetricChart {
        width: parent.width; implicitHeight: 76
        series: [{values: root.values, color: root.tone}]
        capacity: root.slots
        maximum: 100
        shade: root.charging
        shadeColor: root.tone
    }
    Item {
        id: marks
        width: parent.width; height: 14
        readonly property bool twelveHour: /a/i.test(Qt.locale().timeFormat(Locale.ShortFormat).replace(/'[^']*'/g, ""))
        readonly property var list: {
            const finish = root.end, start = finish - root.span, out = [];
            if (!(finish > 0)) return out;
            const place = d => (d.getTime() / 1000 - start) / root.span;
            if (root.span > 86400) {
                // Each day's name under its middle; the locale names the days.
                const noon = new Date(start * 1000);
                noon.setHours(12, 0, 0, 0);
                for (let d = noon; d.getTime() / 1000 < finish; d = new Date(d.getFullYear(), d.getMonth(), d.getDate() + 1, 12))
                    if (d.getTime() / 1000 > start) out.push({at: place(d), text: Qt.locale().dayName(d.getDay(), Locale.ShortFormat)});
                return out;
            }
            // Every six hours on the clock, placed where it falls; the locale says 6 AM or 06:00.
            const first = new Date(start * 1000);
            first.setMinutes(0, 0, 0);
            do first.setHours(first.getHours() + 1); while (first.getHours() % 6);
            for (let d = first; d.getTime() / 1000 < finish; d = new Date(d.getTime() + 6 * 3600 * 1000))
                out.push({at: place(d), text: Qt.formatTime(d, twelveHour ? "h AP" : "HH:mm")});
            return out;
        }
        Repeater {
            model: marks.list
            delegate: UiText {
                required property var modelData
                x: Math.max(0, Math.min(marks.width - width, marks.width * modelData.at - width / 2))
                text: modelData.text; role: "caption"; numeric: true
            }
        }
    }
}
