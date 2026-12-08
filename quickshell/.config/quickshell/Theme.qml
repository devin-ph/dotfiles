pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "Palette.js" as Palette

Singleton {
    id: root
    // Three-Role Quiet Botanical Typography (DESIGN.md §5.1, ADR-0015):
    // Lora for calm low-frequency editorial display, Be Vietnam Pro for upright crisp UI chrome,
    // Maple Mono for organic technical readouts and timestamps.
    readonly property string serifFont: "Lora"
    readonly property string uiFont: "Be Vietnam Pro"
    readonly property string monoFont: "Maple Mono"
    readonly property string numberFont: monoFont
    // Compatibility alias for pre-Layer-5 UiText roles (bar clock/values stay upright Sans).
    readonly property string displayFont: uiFont

    // Local presentation contract. Palette interpretation happens in theme-update.
    // Restrained Ink Harmony (DESIGN.md §2.3): resting controls stay neutral ink; primary/highlight
    // mark On/Selected states; status roles are reserved strictly for status/severity.
    readonly property var typeScale: ({overline: 10, caption: 10, supporting: 11, body: 12, label: 13,
        title: 15, clock: 14, value: 22, hero: 30})

    // Organic Geometry Tokens (DESIGN.md §3.2).
    readonly property int tightGap: 6
    readonly property int gap: 10
    readonly property int headerGap: 14
    readonly property int sectionGap: 16
    readonly property int inset: 20
    readonly property int barHeight: 40
    readonly property int sheetWidth: 412
    readonly property int sheetRadius: 18
    readonly property int cardRadius: 12
    readonly property int controlRadius: 10
    readonly property int markRadius: 6
    // Matches Hyprland window squircle rounding (hypr/appearance.lua).
    readonly property int windowRadius: 15

    // Compatibility geometry tokens for pre-Layer-5 callers.
    readonly property int islandPad: 3
    readonly property int barControlHeight: 32
    readonly property int barIconSize: 15
    readonly property int islandRadius: 12
    readonly property int controlHeight: 34
    readonly property int iconSize: 16
    readonly property int valueWidth: 40

    readonly property int motionFast: 110
    readonly property int motionPopup: 180
    readonly property int motionIsland: 220
    readonly property int motionGlow: 420
    readonly property int hintDelay: 420

    // Silk & Breath Springs (DESIGN.md §4.1, unit mass) — critically/gently damped, zero bounce.
    // Legacy aliases (`move` -> `glide`, `sheet` -> `bloom`, `bounce` -> `bloom`) remain for
    // pre-Layer-5 callers until Layer 5/6 surfaces migrate.
    readonly property var springs: ({
        glide:  {stiffness: 210, damping: 29, k: 210, c: 29},
        bloom:  {stiffness: 240, damping: 29, k: 240, c: 29},
        reveal: {stiffness: 170, damping: 26, k: 170, c: 26},
        press:  {stiffness: 420, damping: 41, k: 420, c: 41},
        morph:  {stiffness: 280, damping: 33, k: 280, c: 33},
        move:   {stiffness: 210, damping: 29, k: 210, c: 29},
        sheet:  {stiffness: 240, damping: 29, k: 240, c: 29},
        bounce: {stiffness: 240, damping: 29, k: 240, c: 29}
    })

    // Plain eases (breathEase & sheet choreography).
    readonly property int motionGlassFade: 140
    readonly property int motionClose: 150
    readonly property int motionRow: 220
    readonly property int motionRowDelay: 30
    readonly property int motionStagger: 25
    readonly property var curveGlass: [.22, 1, .36, 1, 1, 1]
    readonly property var curveRow: [.22, 1, .36, 1, 1, 1]
    readonly property int pushDistance: 44
    readonly property int motionPushOut: 110
    readonly property int motionPushIn: 150
    readonly property int motionPushDelay: 40
    readonly property var curveEaseIn: [.42, 0, 1, 1, 1, 1]
    readonly property var curveEaseOut: [.22, 1, .36, 1, 1, 1]

    // Presentation only: hints never compete with an interactive sheet.
    property int visibleSheets: 0
    readonly property real disabledOpacity: .42
    // States: hover is a neutral wash of the text colour; selected is a soft ink wash of the
    // accent (12-16%); "on" is solid accent with onAccent content.
    readonly property real hoverAlpha: .07
    readonly property real selectedAlpha: .14
    readonly property real pressedAlpha: .12
    readonly property real focusWidth: 1.5

    // The palette output is the only theme input (ADR-0003).
    readonly property string directory: Quickshell.env("Q0_THEME_DIR") || Quickshell.env("HOME") + "/.config/theme-generated"
    readonly property string source: directory + "/palette.json"
    // valid: the palette on screen is the latest palette output. When the file is missing or
    // invalid the last good palette stays on screen, valid turns false and error says why.
    property bool valid: false
    property int revision: 0
    property string error: "Waiting for the palette output"

    // Animation runs from `from` to `to` along the transition clock via OKLab interpolation.
    // The first valid palette is applied at once (blocking read, no animation).
    property bool loaded: false
    property var from: Palette.colors(Palette.FALLBACK)
    property var to: Palette.colors(Palette.FALLBACK)
    property real progress: 1
    property var curve: [.22, 1, .36, 1, 1, 1]
    property var clock: ({start: null, duration: 0, bezier: [.22, 1, .36, 1]})
    property int duration: 0
    property string appliedKey: ""
    readonly property bool transitioning: fadeAnimation.running
    readonly property var shown: Palette.blend(from, to, progress)
    readonly property var tonePlan: Palette.tonePlan(to)
    readonly property var presented: Palette.presentation(shown, tonePlan)

    // Polarity, wallpaper hue swatches, and animated Washi/Shoji surface policy (DESIGN.md §2–3).
    readonly property string polarity: shown.polarity
    readonly property bool isLight: shown.isLight
    readonly property real brightness: shown.brightness
    readonly property var swatches: to.swatches
    readonly property real washiAlpha: shown.surface.washi_alpha
    readonly property real veilAlpha: shown.surface.veil_alpha
    readonly property real grainOpacity: shown.surface.grain_opacity
    readonly property real scrimAlpha: shown.surface.scrim_alpha
    readonly property real shadowAlpha: shown.surface.shadow_alpha
    readonly property real borderAlpha: shown.surface.border_alpha
    readonly property real borderActiveAlpha: shown.surface.border_active_alpha

    // Every semantic role as an OKLab-animated colour: Theme.roles.<role>.
    readonly property QtObject roles: QtObject {
        readonly property color background: root.shown.roles.background
        readonly property color background_alt: root.shown.roles.background_alt
        readonly property color surface: root.shown.roles.surface
        readonly property color surface_alt: root.shown.roles.surface_alt
        readonly property color foreground: root.shown.roles.foreground
        readonly property color foreground_muted: root.shown.roles.foreground_muted
        readonly property color foreground_bright: root.shown.roles.foreground_bright
        readonly property color accent: root.shown.roles.accent
        readonly property color accent_bright: root.shown.roles.accent_bright
        readonly property color accent_alt: root.shown.roles.accent_alt
        readonly property color accent_alt_bright: root.shown.roles.accent_alt_bright
        readonly property color border: root.shown.roles.border
        readonly property color border_active: root.shown.roles.border_active
        readonly property color border_active_bright: root.shown.roles.border_active_bright
        readonly property color selection: root.shown.roles.selection
        readonly property color success: root.shown.roles.success
        readonly property color success_bright: root.shown.roles.success_bright
        readonly property color warning: root.shown.roles.warning
        readonly property color warning_bright: root.shown.roles.warning_bright
        readonly property color error: root.shown.roles.error
        readonly property color error_bright: root.shown.roles.error_bright
        readonly property color info: root.shown.roles.info
        readonly property color info_bright: root.shown.roles.info_bright
        readonly property color on_accent: root.shown.roles.on_accent
        readonly property color on_accent_alt: root.shown.roles.on_accent_alt
        readonly property color on_selection: root.shown.roles.on_selection
        readonly property color on_error: root.shown.roles.on_error
        readonly property color on_warning: root.shown.roles.on_warning
        readonly property color on_success: root.shown.roles.on_success
        readonly property color on_info: root.shown.roles.on_info
        readonly property color shadow: root.shown.roles.shadow
    }

    // Legacy glass alphas, animated alongside surface policy.
    readonly property QtObject glass: QtObject {
        readonly property real bgAlpha: root.shown.glass.bg_alpha
        readonly property real surfaceAlpha: root.shown.glass.surface_alpha
        readonly property real popupAlpha: root.shown.glass.popup_alpha
    }

    // UI host presentation colours derived from animated semantic roles (Palette.presentation).
    readonly property QtObject palette: QtObject {
        readonly property color bg: root.presented.bg
        readonly property color bgAlt: root.presented.bgAlt
        readonly property color surface: root.presented.surface
        readonly property color surfaceAlt: root.presented.surfaceAlt
        readonly property color text: root.presented.text
        readonly property color muted: root.presented.muted
        readonly property color bright: root.presented.bright
        readonly property color foregroundBright: root.presented.foregroundBright
        readonly property color primary: root.presented.primary
        readonly property color highlight: root.presented.highlight
        readonly property color focus: root.presented.focus
        readonly property color selectionFill: root.presented.selectionFill
        readonly property color onSelection: root.presented.onSelection
        readonly property color onAccent: root.presented.onAccent
        readonly property color onAccentAlt: root.presented.onAccentAlt
        readonly property color onError: root.presented.onError
        // Suffixed with `Fill` so QML does not treat `onWarning`/`onSuccess`/`onInfo`/`onCritical`
        // as signal-handler collisions against the `warning`/`success`/`info`/`critical` properties.
        readonly property color onWarningFill: root.presented.onWarningFill
        readonly property color onSuccessFill: root.presented.onSuccessFill
        readonly property color onInfoFill: root.presented.onInfoFill
        readonly property color onCriticalFill: root.presented.onCriticalFill
        readonly property color edge: root.presented.edge
        readonly property color edgeActive: root.presented.edgeActive
        readonly property color divider: root.presented.divider
        readonly property color bar: root.presented.bar
        readonly property color veil: root.presented.veil
        readonly property color popup: root.presented.popup
        readonly property color washi: root.presented.washi
        readonly property color card: root.presented.card
        readonly property color cardRaised: root.presented.cardRaised
        readonly property color shadow: root.presented.shadow
        readonly property color scrim: root.presented.scrim
        readonly property color success: root.presented.success
        readonly property color warning: root.presented.warning
        readonly property color critical: root.presented.critical
        readonly property color successBright: root.presented.successBright
        readonly property color warningBright: root.presented.warningBright
        readonly property color criticalBright: root.presented.criticalBright
        readonly property color info: root.presented.info
        readonly property color infoBright: root.presented.infoBright
        // Compatibility aliases for pre-Layer-5 module callers (Restrained Ink Harmony).
        readonly property color toneCpu: root.presented.toneCpu
        readonly property color toneGpu: root.presented.toneGpu
        readonly property color toneMemory: root.presented.toneMemory
        readonly property color toneDisk: root.presented.toneDisk
        readonly property color toneNotifications: root.presented.toneNotifications
        readonly property color toneMedia: root.presented.toneMedia
        readonly property color toneAudio: root.presented.toneAudio
        readonly property color toneConnectivity: root.presented.toneConnectivity
        readonly property color toneBattery: root.presented.toneBattery
        readonly property color tonePower: root.presented.tonePower
        readonly property color toneCalendar: root.presented.toneCalendar
        readonly property color toneDiskWrite: root.presented.toneDiskWrite
        readonly property color toneInput: root.presented.toneInput
    }

    // Restrained Ink Harmony (DESIGN.md §2.3): calm primary mineral ink across metrics & controls.
    function metricTone(key: string): color {
        return palette.primary;
    }

    // Returns explicit `sheetTone` if an ancestor sets one (e.g. MediaSheet's ArtTone),
    // otherwise calm primary ink. Keeps signature compatible with existing callers.
    function toneFor(item: var): color {
        if (item && typeof item === "object") {
            for (let it = item; it; it = it.parent)
                if (it.sheetTone !== undefined) return it.sheetTone;
        }
        return palette.primary;
    }

    function fade(c: color, opacity: real): color { return Qt.rgba(c.r, c.g, c.b, opacity); }
    function hex(c: color): string { return String(c); }
    function mix(a: color, b: color, amount: real): color { return Palette.blend(a, b, amount); }

    function apply(text: string): void {
        let next;
        try { next = Palette.read(text); }
        catch (e) { valid = false; error = String(e.message || e); return; } // Last good palette stays.
        const key = JSON.stringify([next.polarity, next.swatches, next.roles, next.surface, next.glass]);
        if (key !== appliedKey) {
            const target = Palette.colors(next);
            const ms = loaded ? Math.round(Palette.remaining(next.transition, Date.now())) : 0;
            const current = shown;
            fadeAnimation.stop();
            clock = next.transition;
            duration = ms;
            curve = next.transition.bezier.concat([1, 1]);
            from = loaded ? current : target;
            to = target;
            progress = ms > 0 ? 0 : 1;
            if (ms > 0) fadeAnimation.start();
            appliedKey = key;
            revision++;
        }
        loaded = true;
        valid = true;
        error = "";
    }

    // What the theme inspection IPC reports (`qs ipc call theme inspect`).
    function inspection(): var {
        const roleValues = {}, names = {};
        for (const name of Palette.ALL_ROLES) roleValues[name] = hex(shown.roles[name]);
        for (const name of Palette.PRESENTATION) names[name] = hex(palette[name]);
        return {
            valid: valid, revision: revision, error: error, source: source,
            polarity: polarity, isLight: isLight, brightness: brightness, swatches: swatches,
            washiAlpha: washiAlpha, veilAlpha: veilAlpha, grainOpacity: grainOpacity,
            scrimAlpha: scrimAlpha, shadowAlpha: shadowAlpha,
            borderAlpha: borderAlpha, borderActiveAlpha: borderActiveAlpha,
            uiFont: uiFont, serifFont: serifFont, monoFont: monoFont,
            roles: roleValues,
            surface: {
                washi_alpha: washiAlpha, veil_alpha: veilAlpha, grain_opacity: grainOpacity,
                scrim_alpha: scrimAlpha, shadow_alpha: shadowAlpha,
                border_alpha: borderAlpha, border_active_alpha: borderActiveAlpha
            },
            glass: {bg_alpha: glass.bgAlpha, surface_alpha: glass.surfaceAlpha, popup_alpha: glass.popupAlpha},
            palette: names, tones: tonePlan,
            transition: {running: fadeAnimation.running, progress: progress, duration: duration,
                start: clock.start, bezier: clock.bezier}
        };
    }

    NumberAnimation {
        id: fadeAnimation
        target: root
        property: "progress"
        from: 0; to: 1
        duration: Math.max(1, root.duration)
        easing.type: Easing.BezierSpline
        easing.bezierCurve: root.curve
    }
    FileView {
        id: file
        path: root.source
        blockLoading: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: root.apply(text())
        onLoadFailed: error => { root.valid = false; root.error = "Palette output unavailable: " + FileViewError.toString(error); }
    }
    // Blocking first read: the palette is on the first frame, or valid stays false.
    Component.onCompleted: {
        const text = file.text();
        if (file.loaded) apply(text);
        else { valid = false; error = "Palette output unavailable: " + source; }
    }
    IpcHandler {
        target: "theme"
        function inspect(): string { return JSON.stringify(root.inspection()); }
    }
}
