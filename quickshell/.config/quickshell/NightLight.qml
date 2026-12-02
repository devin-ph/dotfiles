pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Night light: the screen's colours warmed to about 4500 K by hyprsunset, which runs only while
// it is on (stopping it puts the colours back). It is turned on by hand, or from sunset to sunrise:
// the sun's times are worked out here (NOAA's approximation) from where the time zone lies
// (zone1970.tab), with no location service and no network. A change by hand lasts until the
// schedule's next sunset or sunrise. Both choices are saved (statePath night-light.json) and come
// back at the next login. Without hyprsunset it stays unavailable and nothing offers it.
Singleton {
    id: root
    readonly property int temperature: 4500
    property bool available: false
    property bool on: false
    property bool schedule: false
    // The time zone's place in degrees, {lat, lon}; null when zone1970.tab does not list it.
    property var place: null
    readonly property bool scheduleAvailable: !!place
    property date now: new Date()
    readonly property var today: place ? sunTimes(now) : null
    readonly property var tomorrow: place ? sunTimes(new Date(now.getFullYear(), now.getMonth(), now.getDate() + 1)) : null
    readonly property bool night: !!today && (now < today.rise || now >= today.set)
    readonly property var nextSunrise: !today ? null : now < today.rise ? today.rise : tomorrow ? tomorrow.rise : null
    readonly property var nextSunset: !today ? null : now < today.set ? today.set : tomorrow ? tomorrow.set : null
    function time(date: var): string { return date ? date.toLocaleTimeString(Qt.locale(), Locale.ShortFormat) : ""; }
    // What night light is doing, for its card: "On until 5:56 AM", "Turns on at 5:29 PM"…
    readonly property string detail: schedule && today
        ? (on ? "On until " + time(nextSunrise) : "Turns on at " + time(nextSunset))
        : on ? "On until turned off" : "Off"
    // The night, for the schedule's card: "5:29 PM – 5:56 AM".
    readonly property string hours: today ? time(today.set) + " – " + time(today.rise) : ""
    // The clock only ticks here while the schedule runs; a view that shows the times reads it anew.
    function refresh(): void { now = new Date(); }
    function set(value: bool): void { on = value; save(); }
    function toggle(): void { set(!on); }
    // Switching the schedule on leaves night light as it is until the next sunset or sunrise.
    function setSchedule(value: bool): void {
        schedule = value;
        now = new Date();
        wasNight = night;
        save();
    }
    // When night light was last set, so a change by hand outlives a login within the same night or day.
    property real savedAt: 0
    function save(): void { savedAt = Date.now(); saved.setText(JSON.stringify({on: on, schedule: schedule, at: savedAt}) + "\n"); }
    function nightAt(date: var): bool { const sun = sunTimes(date); return !!sun && (date < sun.rise || date >= sun.set); }
    // At login, night light is where the schedule has it now, unless it was set within this same
    // stretch of night or day; afterwards only sunset and sunrise move it. It works the night out
    // itself: run from onPlaceChanged, today and night have not caught up with the place yet.
    function follow(): void {
        now = new Date();
        if (!place) return;
        const isNight = nightAt(now);
        wasNight = isNight;
        if (!schedule || !sunTimes(now)) return;
        const at = new Date(savedAt), sameStretch = savedAt > 0 && now - at < 12 * 3600 * 1000 && nightAt(at) === isNight;
        if (!sameStretch) on = isNight;
    }
    property bool wasNight: false
    onPlaceChanged: if (schedule) follow()
    Timer {
        // A minute is close enough for sunset; a short interval also survives suspend.
        running: root.schedule && root.scheduleAvailable
        interval: 60000; repeat: true
        onTriggered: {
            root.now = new Date();
            if (root.night !== root.wasNight) { root.wasNight = root.night; root.set(root.night); }
        }
    }
    // Sunrise and sunset on the given day, as Dates; null where the sun does not rise or set.
    function sunTimes(date: var): var {
        const rad = Math.PI / 180;
        const midnight = new Date(date.getFullYear(), date.getMonth(), date.getDate());
        const day = Math.round((Date.UTC(date.getFullYear(), date.getMonth(), date.getDate()) - Date.UTC(date.getFullYear(), 0, 1)) / 864e5) + 1;
        const g = 2 * Math.PI / 365 * (day - 1);
        const eq = 229.18 * (.000075 + .001868 * Math.cos(g) - .032077 * Math.sin(g) - .014615 * Math.cos(2 * g) - .040849 * Math.sin(2 * g));
        const decl = .006918 - .399912 * Math.cos(g) + .070257 * Math.sin(g) - .006758 * Math.cos(2 * g) + .000907 * Math.sin(2 * g)
            - .002697 * Math.cos(3 * g) + .00148 * Math.sin(3 * g);
        const lat = place.lat * rad;
        const cosHa = Math.cos(90.833 * rad) / (Math.cos(lat) * Math.cos(decl)) - Math.tan(lat) * Math.tan(decl);
        if (cosHa < -1 || cosHa > 1) return null;
        const ha = Math.acos(cosHa) / rad, zone = -midnight.getTimezoneOffset();
        const at = minutes => new Date(midnight.getTime() + Math.round(minutes) * 60000);
        return {rise: at(720 - 4 * (place.lon + ha) - eq + zone), set: at(720 - 4 * (place.lon - ha) - eq + zone)};
    }
    // ±DDMM[SS]±DDDMM[SS] (zone1970.tab) to degrees.
    function parsePlace(text: string): var {
        const m = text.trim().match(/^([+-])(\d{2})(\d{2})(\d{2})?([+-])(\d{3})(\d{2})(\d{2})?$/);
        if (!m) return null;
        const deg = (sign, d, mm, ss) => (sign === "-" ? -1 : 1) * (Number(d) + Number(mm) / 60 + Number(ss || 0) / 3600);
        return {lat: deg(m[1], m[2], m[3], m[4]), lon: deg(m[5], m[6], m[7], m[8])};
    }
    Process {
        command: ["sh", "-c", "z=$(readlink -f /etc/localtime); z=${z#*/zoneinfo/}; z=${z#posix/}; z=${z#right/}; "
            + "awk -F '\\t' -v z=\"$z\" '$3 == z { print $2 }' /usr/share/zoneinfo/zone1970.tab"]
        running: true
        stdout: StdioCollector { onStreamFinished: root.place = root.parsePlace(text) }
    }
    Process {
        command: ["sh", "-c", "command -v hyprsunset"]
        running: true
        onExited: code => root.available = code === 0
    }
    FileView {
        id: saved
        path: Quickshell.statePath("night-light.json")
        blockLoading: true
        printErrors: false
        atomicWrites: true
        onLoaded: {
            try { const v = JSON.parse(text()); root.on = v.on === true; root.schedule = v.schedule === true; root.savedAt = Number(v.at) || 0; } catch (e) {}
        }
    }
    Process {
        running: root.available && root.on
        command: ["hyprsunset", "-t", String(root.temperature)]
    }
}
