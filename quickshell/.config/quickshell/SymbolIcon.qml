pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import Quickshell

// A Phosphor v2.1.1 icon (icons/phosphor/{light,duotone}, fetched by scripts/fetch-icons.sh),
// rendered via Image + MultiEffect so dual-layer SVG opacity (duotone's 20% interior ink wash)
// renders authentically in any `ink` colour (DESIGN.md §5.2).
// Resting state uses `light`; `filled: true` (on / selected) crossfades smoothly to `duotone`
// on Theme.springs.morph. Level icons (Wi-Fi, battery, volume) stay in `light` so their level
// reads clearly. Legacy weights ("bold", "regular") map cleanly to "light".
Item {
    id: root
    required property string name
    property color ink: Theme.palette.text
    property string category: "status"
    property bool filled: false
    // Default weight is Phosphor "light"; legacy "bold"/"regular" values map cleanly to "light".
    property string weight: "light"
    readonly property string resolvedWeight: (weight === "bold" || weight === "regular" || !weight.length) ? "light" : weight

    // `local/<name>` falls through to the Phosphor file of that name when the table has no entry.
    readonly property string glyph: glyphOf(name)
    function glyphOf(n: string): string {
        return n.startsWith("local/") ? (map(n.slice(6)) || n.slice(6)) : map(n.replace(/^[a-z]+\//, ""));
    }
    readonly property bool level: /^(wifi|battery|speaker)-/.test(glyph)
    readonly property bool showFill: filled && !level && glyph.length > 0
    readonly property color solidInk: Qt.rgba(ink.r, ink.g, ink.b, 1.0)

    // Recomputes glyph directly so changing `name` never briefly points at an empty Adwaita path.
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
            // Polkit prompt (S22) and security icons.
            "shield-check": "shield-check", "security-high": "shield-check", "dialog-password": "shield-check",
            "key": "key", "password": "key",
            "eye": "eye", "view-reveal": "eye", "password-show-on": "eye",
            "eye-slash": "eye-slash", "view-conceal": "eye-slash", "password-show-off": "eye-slash",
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

    property bool seeded: false
    Spring { id: morph; value: root.showFill ? 1 : 0 }
    Component.onCompleted: { morph.jump(showFill ? 1 : 0); seeded = true; }
    onShowFillChanged: if (seeded) morph.to(showFill ? 1 : 0, Theme.springs.morph); else morph.jump(showFill ? 1 : 0)

    readonly property size iconSourceSize: Qt.size(
        Math.max(1, Math.ceil(root.width * (Screen.devicePixelRatio || 1))),
        Math.max(1, Math.ceil(root.height * (Screen.devicePixelRatio || 1))))

    Item {
        anchors.fill: parent
        opacity: Math.max(0, Math.min(1, 1 - morph.value)) * root.ink.a
        visible: opacity > 0.001 && lightImg.source.toString().length > 0
        Image {
            id: lightImg
            anchors.fill: parent
            source: root.path(root.resolvedWeight)
            sourceSize: root.iconSourceSize
            fillMode: Image.PreserveAspectFit
            smooth: true
            visible: false
        }
        MultiEffect {
            anchors.fill: lightImg
            source: lightImg
            // Lift black currentColor SVG glyphs to white before tinting so both solid strokes
            // and duotone's 20% opacity interior wash render in the exact target `ink` colour.
            brightness: 1.0
            colorization: 1.0
            colorizationColor: root.solidInk
        }
    }

    Item {
        anchors.fill: parent
        opacity: Math.max(0, Math.min(1, morph.value)) * root.ink.a
        visible: opacity > 0.001 && duotoneImg.source.toString().length > 0
        Image {
            id: duotoneImg
            anchors.fill: parent
            source: root.showFill || morph.value > 0.001 ? root.path("duotone") : ""
            sourceSize: root.iconSourceSize
            fillMode: Image.PreserveAspectFit
            smooth: true
            visible: false
        }
        MultiEffect {
            anchors.fill: duotoneImg
            source: duotoneImg
            brightness: 1.0
            colorization: 1.0
            colorizationColor: root.solidInk
        }
    }
}
