pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "Palette.js" as Palette

Singleton {
    id: root
    // Type system: Inter for the interface, Inter Display for large figures (clock, heroes),
    // JetBrains Mono for technical readouts (metrics, measurements, timestamps).
    readonly property string uiFont: "Inter"
    readonly property string displayFont: "Inter Display"
    readonly property string monoFont: "JetBrains Mono"
    readonly property string numberFont: monoFont
    // Local presentation contract. Palette interpretation happens in theme-update.
    // Primary = on/selected; highlight = noteworthy; focus = keyboard focus; status colors = status only.
    readonly property var typeScale: ({overline: 10, caption: 10, supporting: 11, body: 12, label: 13,
        title: 15, clock: 14, value: 22, hero: 30})
    readonly property int tightGap: 4
    readonly property int gap: 8
    // Inside an island, around its row of 32 px controls.
    readonly property int islandPad: 3
    readonly property int headerGap: 12
    readonly property int inset: 16
    readonly property int sectionGap: 14
    readonly property int barHeight: 38
    readonly property int barControlHeight: 32
    readonly property int barIconSize: 15
    readonly property int islandRadius: 9
    readonly property int sheetRadius: 12
    readonly property int controlRadius: 7
    // Cards, tiles and the segmented control.
    readonly property int cardRadius: controlRadius + 3
    // Small marks inside a row: key caps, thumbnails.
    readonly property int markRadius: controlRadius - 2
    // Hyprland's window rounding (hypr/appearance.lua).
    readonly property int windowRadius: 10
    readonly property int controlHeight: 34
    readonly property int iconSize: 16
    readonly property int valueWidth: 40
    readonly property int sheetWidth: 392
    readonly property int motionFast: 110
    readonly property int motionPopup: 180
    readonly property int motionIsland: 220
    // A selection's glow (the launcher), coming up and dying away slowly on purpose.
    readonly property int motionGlow: 420
    readonly property int hintDelay: 420
    // Springs (Spring.qml): stiffness k and damping c on a unit mass. One, `move`, for everything
    // that travels or resizes (pages, the glass's height, islands, highlights, pills, switches,
    // levels settling); the others on purpose: a sheet's entrance, presses, a tile's reveal, an
    // icon's bounce and the play/pause morph.
    readonly property var springs: ({
        move: {k: 300, c: 30}, sheet: {k: 320, c: 27}, reveal: {k: 180, c: 27},
        press: {k: 700, c: 40}, bounce: {k: 520, c: 13}, morph: {k: 420, c: 30}})
    // Plain eases: fades, the rows arriving in sequence and the sheet closing.
    readonly property int motionGlassFade: 140
    readonly property int motionClose: 150
    readonly property int motionRow: 220
    readonly property int motionRowDelay: 30
    readonly property int motionStagger: 25
    readonly property var curveGlass: [.2, .6, .3, 1, 1, 1]
    readonly property var curveRow: [.2, .7, .2, 1, 1, 1]
    // The panel push: the leaving page fades out (ease-in) as the arriving one fades in (ease-out)
    // a moment later, each sliding pushDistance on springs.move.
    readonly property int pushDistance: 44
    readonly property int motionPushOut: 110
    readonly property int motionPushIn: 150
    readonly property int motionPushDelay: 40
    readonly property var curveEaseIn: [.42, 0, 1, 1, 1, 1]
    readonly property var curveEaseOut: [0, 0, .58, 1, 1, 1]
    // Presentation only: hints never compete with an interactive sheet.
    property int visibleSheets: 0
    readonly property real disabledOpacity: .42
    // States: hover is a neutral wash of the text colour; selected is a tint of the accent;
    // "on" is the solid accent (with onAccent content).
    readonly property real hoverAlpha: .08
    readonly property real selectedAlpha: .22
    readonly property real pressedAlpha: .14
    readonly property real focusWidth: 1.5
    // The palette output is the only theme input (ADR-0003).
    readonly property string directory: Quickshell.env("Q0_THEME_DIR") || Quickshell.env("HOME") + "/.config/theme-generated"
    readonly property string source: directory + "/palette.json"
    // valid: the palette on screen is the latest palette output. When the file is missing or
    // invalid the last good palette stays on screen, valid turns false and error says why.
    property bool valid: false
    property int revision: 0
    property string error: "Waiting for the palette output"
    // Animation runs from `from` to `to` along the transition clock. The first valid palette
    // is applied at once (blocking read, no animation), so the first frame is already themed.
    property bool loaded: false
    property var from: Palette.colors(Palette.FALLBACK)
    property var to: Palette.colors(Palette.FALLBACK)
    property real progress: 1
    property var curve: [.4, 0, .2, 1, 1, 1]
    property var clock: ({start: null, duration: 0, bezier: [.4, 0, .2, 1]})
    property int duration: 0
    property string appliedKey: ""
    readonly property bool transitioning: fadeAnimation.running
    readonly property var shown: Palette.blend(from, to, progress)
    // Which palette role each module's tone uses, from the target palette (stable mid-transition).
    readonly property var tonePlan: Palette.tonePlan(to)
    readonly property var presented: Palette.presentation(shown, tonePlan)
    // Every semantic role as an animated colour: Theme.roles.<role>.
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
        readonly property color on_selection: root.shown.roles.on_selection
        readonly property color on_error: root.shown.roles.on_error
        readonly property color shadow: root.shown.roles.shadow
    }
    // Glass policy alphas, animated with the roles.
    readonly property QtObject glass: QtObject {
        readonly property real bgAlpha: root.shown.glass.bg_alpha
        readonly property real surfaceAlpha: root.shown.glass.surface_alpha
        readonly property real popupAlpha: root.shown.glass.popup_alpha
    }
    // The bar's presentation names, derived from the animated roles (Palette.presentation).
    readonly property QtObject palette: QtObject {
        readonly property color text: root.presented.text
        readonly property color muted: root.presented.muted
        readonly property color bright: root.presented.bright
        readonly property color primary: root.presented.primary
        readonly property color highlight: root.presented.highlight
        readonly property color focus: root.presented.focus
        readonly property color selectionFill: root.presented.selectionFill
        readonly property color onSelection: root.presented.onSelection
        readonly property color onAccent: root.presented.onAccent
        readonly property color edge: root.presented.edge
        readonly property color bar: root.presented.bar
        readonly property color popup: root.presented.popup
        readonly property color card: root.presented.card
        readonly property color cardRaised: root.presented.cardRaised
        readonly property color shadow: root.presented.shadow
        readonly property color success: root.presented.success
        readonly property color warning: root.presented.warning
        readonly property color critical: root.presented.critical
        readonly property color successBright: root.presented.successBright
        readonly property color warningBright: root.presented.warningBright
        readonly property color criticalBright: root.presented.criticalBright
        readonly property color info: root.presented.info
        readonly property color infoBright: root.presented.infoBright
        readonly property color onCritical: root.presented.onCritical
        // Module tones: each metric, control and its sheet carries one colour of the palette.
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
    function metricTone(key: string): color {
        return ({CPU: palette.toneCpu, GPU: palette.toneGpu, MEM: palette.toneMemory, DSK: palette.toneDisk})[key] || palette.primary;
    }
    // The tone of the sheet an item sits in (its `sheetTone`), else the primary accent. Reads
    // each parent, so a binding follows reparenting and the sheet's tone.
    function toneFor(item: var): color {
        for (let it = item; it; it = it.parent)
            if (it.sheetTone !== undefined) return it.sheetTone;
        return palette.primary;
    }
    function fade(c: color, opacity: real): color { return Qt.rgba(c.r, c.g, c.b, opacity); }
    function apply(text: string): void {
        let next;
        try { next = Palette.read(text); }
        catch (e) { valid = false; error = String(e.message || e); return; } // Last good palette stays.
        const key = JSON.stringify([next.roles, next.glass]);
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
    function hex(c: color): string { return String(c); }
    function mix(a: color, b: color, amount: real): color { return Qt.rgba(a.r + (b.r - a.r) * amount, a.g + (b.g - a.g) * amount, a.b + (b.b - a.b) * amount, a.a + (b.a - a.a) * amount); }
    // What the theme inspection IPC reports (`qs ipc call theme inspect`).
    function inspection(): var {
        const roleValues = {}, names = {};
        for (const name of Palette.ALL_ROLES) roleValues[name] = hex(shown.roles[name]);
        for (const name of Palette.PRESENTATION) names[name] = hex(palette[name]);
        return {valid: valid, revision: revision, error: error, source: source, roles: roleValues,
            glass: {bg_alpha: glass.bgAlpha, surface_alpha: glass.surfaceAlpha, popup_alpha: glass.popupAlpha},
            palette: names, tones: tonePlan,
            transition: {running: fadeAnimation.running, progress: progress, duration: duration,
                start: clock.start, bezier: clock.bezier}};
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
