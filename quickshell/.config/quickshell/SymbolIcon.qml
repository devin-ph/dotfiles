import QtQuick
import QtQuick.Controls
import Quickshell

// A one-colour Phosphor icon (icons/phosphor, fetched by scripts/fetch-icons.sh), tinted with
// `ink`. Small icons (≤ 18 px: the bar, rows in sheets) use the Bold weight so they hold up at
// that size; larger ones use Regular. `filled` crossfades to the Fill weight for an on or
// selected state; level icons (Wi-Fi, battery, volume) stay outlined so their level reads.
// Callers use freedesktop names (with or without a category) or `local/<name>`; both map onto
// Phosphor names. Anything unmapped falls back to Adwaita's symbolic icon.
Item {
    id: root
    required property string name
    property color ink: Theme.palette.text
    property string category: "status"
    property bool filled: false
    // `local/<name>` falls through to the Phosphor file of that name when the table has no entry.
    readonly property string glyph: glyphOf(name)
    function glyphOf(n: string): string { return n.startsWith("local/") ? (map(n.slice(6)) || n.slice(6)) : map(n.replace(/^[a-z]+\//, "")); }
    readonly property bool level: /^(wifi|battery|speaker)-/.test(glyph)
    property string weight: Math.min(width, height) <= 18 ? "bold" : "regular"
    readonly property bool showFill: filled && !level && glyph.length > 0
    // The glyph worked out again here: read as a property, it can still hold the last name's while
    // the name changes, and an empty one briefly points at Adwaita.
    function path(w: string): string {
        if (!name.length) return "";
        const g = glyphOf(name);
        if (g.length) return "file://" + Quickshell.shellPath("icons/phosphor/" + w + "/" + g + ".svg");
        return "file:///usr/share/icons/Adwaita/symbolic/" + (name.includes("/") ? name : category + "/" + name) + "-symbolic.svg";
    }
    function map(n: string): string {
        const table = {
            "audio-volume-high": "speaker-high", "audio-volume-medium": "speaker-low", "audio-volume-low": "speaker-none",
            "audio-volume-muted": "speaker-slash", "microphone-sensitivity-muted": "microphone-slash", "audio-input-microphone": "microphone",
            "preferences-system-notifications": "bell", "notifications-disabled": "bell-slash",
            "network-wireless-disabled": "wifi-slash", "network-wireless-offline": "wifi-none", "network-error": "wifi-x",
            "network-wired": "network", "bluetooth-active": "bluetooth", "bluetooth-disabled": "bluetooth-slash",
            "battery-missing": "battery-warning", "battery-caution": "battery-warning", "system-shutdown": "power", "system-reboot": "arrow-clockwise",
            "system-log-out": "sign-out", "system-lock-screen": "lock", "system-search": "magnifying-glass",
            "display-brightness": "sun", "media-playback-start": "play", "media-playback-pause": "pause",
            "media-skip-backward": "skip-back", "media-skip-forward": "skip-forward", "audio-x-generic": "music-note",
            "window-close": "x", "go-previous": "caret-left", "go-next": "caret-right", "go-down": "caret-down", "go-up": "caret-up",
            "dialog-warning": "warning", "audio-headphones": "headphones", "audio-headset": "headset",
            "input-keyboard": "keyboard", "input-mouse": "mouse", "phone": "device-mobile", "computer": "desktop",
            "weather-clear-night": "moon",
            // The shell's own names.
            "sleep": "moon", "metric-cpu": "cpu", "metric-gpu": "monitor",
            "metric-memory": "memory", "metric-disk": "hard-drives"
        };
        if (table[n]) return table[n];
        if (/^microphone-sensitivity-(high|medium|low)$/.test(n)) return "microphone";
        let m = n.match(/^network-wireless-signal-(excellent|good|ok|weak|none)$/);
        if (m) return ({excellent: "wifi-high", good: "wifi-medium", ok: "wifi-low", weak: "wifi-low", none: "wifi-none"})[m[1]];
        m = n.match(/^battery-level-(\d+)(-charging|-charged|-plugged-in)?$/);
        if (m) {
            if (m[2] === "-charging") return "battery-charging";
            if (m[2]) return "battery-plus";
            const level = Number(m[1]);
            return level >= 90 ? "battery-full" : level >= 60 ? "battery-high" : level >= 40 ? "battery-medium" : level >= 20 ? "battery-low" : "battery-empty";
        }
        return "";
    }
    Behavior on ink { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionPopup } }
    implicitWidth: Theme.iconSize; implicitHeight: Theme.iconSize
    component IconLayer: Button {
        anchors.fill: parent
        icon.width: root.width; icon.height: root.height
        icon.color: root.ink
        display: AbstractButton.IconOnly
        background: null
        padding: 0
        // Only a picture: the pointer goes to what lies under it (a row's › would take the row's hover).
        enabled: false
        hoverEnabled: false
        Behavior on opacity { NumberAnimation { duration: Theme.motionPopup; easing.type: Easing.OutQuint } }
    }
    IconLayer { icon.source: root.path(root.weight); opacity: root.showFill ? 0 : 1 }
    IconLayer { icon.source: root.showFill || opacity > 0 ? root.path("fill") : ""; opacity: root.showFill ? 1 : 0 }
}
