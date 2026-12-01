.pragma library

// The UI host reads only the palette output (theme-generated/palette.json, written by
// theme-update): every role of the semantic palette, the glass policy and the transition
// clock {start (epoch ms or null), duration_ms, bezier} (ADR-0003).

var ROLES = ["background", "background_alt", "surface", "surface_alt",
    "foreground", "foreground_muted", "foreground_bright",
    "accent", "accent_bright", "accent_alt", "accent_alt_bright",
    "border", "border_active", "border_active_bright", "selection",
    "success", "success_bright", "warning", "warning_bright",
    "error", "error_bright", "info", "info_bright",
    "on_accent", "on_selection", "on_error", "shadow"];
// Wallust's distinct raw colours, readable but otherwise untouched (palette-interpreter.py).
// Optional: an older palette output without them falls back to its accent roles.
var EXTRACTED = ["extracted_1", "extracted_2", "extracted_3", "extracted_4", "extracted_5", "extracted_6"];
var EXTRACTED_FALLBACK = ["accent", "accent_alt", "border_active", "selection", "accent_bright", "accent_alt_bright"];
var ALL_ROLES = ROLES.concat(EXTRACTED);
var GLASS = ["bg_alpha", "surface_alpha", "popup_alpha"];

// Neutral greys shown only while no palette output has ever been read (missing or invalid).
var FALLBACK = {
    roles: {background: "#16171a", background_alt: "#1c1d20", surface: "#232427", surface_alt: "#2a2b2e",
        foreground: "#f0f0f0", foreground_muted: "#a8a8a8", foreground_bright: "#ffffff",
        accent: "#a9b4ba", accent_bright: "#c0cace", accent_alt: "#b4aea9", accent_alt_bright: "#cac4bf",
        border: "#4a4b4e", border_active: "#c0cace", border_active_bright: "#dce4e8", selection: "#a9b4ba",
        success: "#8fba8f", success_bright: "#a8d4a8", warning: "#d9a35f", warning_bright: "#f2bc78",
        error: "#e68f8f", error_bright: "#ffa9a9", info: "#7fb2e0", info_bright: "#99ccfa",
        on_accent: "#111214", on_selection: "#111214", on_error: "#1a0d0d", shadow: "#020203"},
    glass: {bg_alpha: .7, surface_alpha: .74, popup_alpha: .9}
};

function color(value) {
    if (!/^#[0-9a-f]{6}$/i.test(value || "")) throw new Error("Invalid semantic color");
    return Qt.rgba(parseInt(value.slice(1, 3), 16) / 255,
                   parseInt(value.slice(3, 5), 16) / 255,
                   parseInt(value.slice(5, 7), 16) / 255, 1);
}

function finite(value) { return typeof value === "number" && isFinite(value); }

// Parses and checks a palette output. Throws on anything incomplete; the caller keeps the
// last good palette. Returns {roles: {name: "#rrggbb"}, glass: {key: alpha}, transition}.
function read(text) {
    let document;
    try { document = JSON.parse(text); } catch (e) { throw new Error("Palette output is not JSON"); }
    if (!document || typeof document !== "object") throw new Error("Palette output is not an object");
    const roles = {}, glass = {}, clock = document.transition;
    for (const name of ROLES) {
        const value = document.roles ? document.roles[name] : undefined;
        if (!/^#[0-9a-f]{6}$/i.test(value || "")) throw new Error("Missing or invalid role: " + name);
        roles[name] = value.toLowerCase();
    }
    EXTRACTED.forEach((name, i) => {
        const value = document.roles ? document.roles[name] : undefined;
        roles[name] = /^#[0-9a-f]{6}$/i.test(value || "") ? value.toLowerCase() : roles[EXTRACTED_FALLBACK[i]];
    });
    for (const key of GLASS) {
        const value = document.glass ? document.glass[key] : undefined;
        if (!finite(value) || value < 0 || value > 1) throw new Error("Missing or invalid glass alpha: " + key);
        glass[key] = value;
    }
    if (!clock || typeof clock !== "object") throw new Error("Missing transition clock");
    if (clock.start !== null && !finite(clock.start)) throw new Error("Invalid transition start");
    if (!finite(clock.duration_ms) || clock.duration_ms < 0) throw new Error("Invalid transition duration");
    const bezier = clock.bezier;
    if (!Array.isArray(bezier) || bezier.length !== 4 || !bezier.every(finite)
            || bezier[0] < 0 || bezier[0] > 1 || bezier[2] < 0 || bezier[2] > 1)
        throw new Error("Invalid transition easing");
    return {roles: roles, glass: glass,
            transition: {start: clock.start, duration: clock.duration_ms, bezier: bezier}};
}

// Milliseconds left on the transition clock at `now`, so a late file still finishes with the
// wallpaper. A preview (start null) or generate-only (duration 0) has no animation.
function remaining(transition, now) {
    if (transition.start === null || transition.duration <= 0) return 0;
    return Math.max(0, Math.min(transition.duration, transition.start + transition.duration - now));
}

// {roles: {name: color}, glass: {key: number}} from a read() result.
function colors(palette) {
    const roles = {};
    for (const name of ROLES) roles[name] = color(palette.roles[name]);
    EXTRACTED.forEach((name, i) => { roles[name] = color(palette.roles[name] || palette.roles[EXTRACTED_FALLBACK[i]]); });
    return {roles: roles, glass: Object.assign({}, palette.glass)};
}

function alpha(c, opacity) { return Qt.rgba(c.r, c.g, c.b, opacity); }
function mix(a, b, amount) {
    return Qt.rgba(a.r * (1 - amount) + b.r * amount,
                   a.g * (1 - amount) + b.g * amount,
                   a.b * (1 - amount) + b.b * amount,
                   a.a * (1 - amount) + b.a * amount);
}

// The colours `progress` of the way from one colours() result to another.
function blend(from, to, progress) {
    if (progress >= 1) return to;
    const roles = {}, glass = {};
    for (const name of ALL_ROLES) roles[name] = mix(from.roles[name], to.roles[name], progress);
    for (const key of GLASS) glass[key] = from.glass[key] + (to.glass[key] - from.glass[key]) * progress;
    return {roles: roles, glass: glass};
}

// Preserve exported hues, applying only the minimum foreground lift needed for
// small text and controls over either wallpaper extreme. No palette extraction.
function luminance(c) {
    function linear(v) { return v <= .04045 ? v / 12.92 : Math.pow((v + .055) / 1.055, 2.4); }
    return .2126 * linear(c.r) + .7152 * linear(c.g) + .0722 * linear(c.b);
}
function contrast(a, b) {
    const x = luminance(a), y = luminance(b);
    return (Math.max(x, y) + .05) / (Math.min(x, y) + .05);
}
// Raises OKLCH lightness only (hue and chroma kept where sRGB allows) until the colour reads on
// every surface, like palette-interpreter.py's lift: the extracted colour stays itself.
function readableAccent(accent, foreground, surfaces) {
    const lab = oklab(accent), C = Math.hypot(lab[1], lab[2]), h = Math.atan2(lab[2], lab[1]);
    for (let L = lab[0]; L <= 1.0001; L += .01) {
        const candidate = L === lab[0] ? accent : oklch(L, C, h);
        // 3:1 is the non-text contrast for icons, fills and bold labels: enough to read over
        // either wallpaper extreme without bleaching the extracted hue toward the foreground.
        if (surfaces.every(surface => contrast(candidate, surface) >= 3)) return candidate;
    }
    return foreground;
}

// OKLab of a colour, for perceptual distances between candidate tones.
function oklab(c) {
    function linear(v) { return v <= .04045 ? v / 12.92 : Math.pow((v + .055) / 1.055, 2.4); }
    const r = linear(c.r), g = linear(c.g), b = linear(c.b);
    const l = Math.cbrt(.4122214708 * r + .5363325363 * g + .0514459929 * b);
    const m = Math.cbrt(.2119034982 * r + .6806995451 * g + .1073969566 * b);
    const s = Math.cbrt(.0883024619 * r + .2817188376 * g + .6299787005 * b);
    return [.2104542553 * l + .7936177850 * m - .0040720468 * s,
            1.9779984951 * l - 2.4285922050 * m + .4505937099 * s,
            .0259040371 * l + .7827717662 * m - .8086757660 * s];
}
function fromOklab(L, A, B) {
    const l = Math.pow(L + .3963377774 * A + .2158037573 * B, 3);
    const m = Math.pow(L - .1055613458 * A - .0638541728 * B, 3);
    const s = Math.pow(L - .0894841775 * A - 1.2914855480 * B, 3);
    return [4.0767416621 * l - 3.3077115913 * m + .2309699292 * s,
            -1.2684380046 * l + 2.6097574011 * m - .3413193965 * s,
            -.0041960863 * l - .7034186147 * m + 1.7076147010 * s];
}
// sRGB colour for OKLCH, reducing chroma at fixed L and hue until it fits the gamut.
function oklch(L, C, h) {
    function encode(v) { return v <= .0031308 ? 12.92 * v : 1.055 * Math.pow(v, 1 / 2.4) - .055; }
    for (let chroma = C; ; chroma = Math.max(0, chroma - .004)) {
        const rgb = fromOklab(L, chroma * Math.cos(h), chroma * Math.sin(h));
        if (chroma <= 0 || rgb.every(v => v >= -1e-4 && v <= 1 + 1e-4))
            return Qt.rgba(...rgb.map(v => Math.max(0, Math.min(1, encode(v)))), 1);
    }
}
// Perceptual distance between two tones, weighting colour over lightness: tones that differ
// only in lightness read as the same colour on the bar.
function distance(a, b) {
    const x = oklab(a), y = oklab(b);
    return Math.hypot((x[0] - y[0]) * .5, x[1] - y[1], x[2] - y[2]);
}

// The bar's and sheets' glass fills. The glass leans slightly toward the wallpaper's accent.
function glassOf(c) {
    const r = c.roles, g = c.glass;
    const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));
    return {bar: alpha(mix(mix(r.background, r.surface_alt, .5), r.accent, .07), clamp(g.bg_alpha + .05, .6, .9)),
            popup: alpha(mix(mix(r.background, r.surface_alt, .6), r.accent, .07), clamp(g.popup_alpha - .1, .7, .92))};
}
// What a colour on the glass may sit over: each glass fill over a black and a white wallpaper.
function backdropsOf(c) {
    const glass = glassOf(c), backdrops = [];
    for (const surface of [glass.bar, glass.popup])
        for (const wallpaper of [0, 1]) backdrops.push(Qt.rgba(surface.r * surface.a + wallpaper * (1 - surface.a),
            surface.g * surface.a + wallpaper * (1 - surface.a), surface.b * surface.a + wallpaper * (1 - surface.a), 1));
    return backdrops;
}

// Modules that carry a tone of their own, in the order they sit on the bar.
var METRIC_TONES = ["toneCpu", "toneGpu", "toneMemory", "toneDisk"];
var CONTROL_TONES = ["toneNotifications", "toneMedia", "toneAudio", "toneConnectivity", "toneBattery", "tonePower"];
// Tones placed by their own rule rather than dealt in order.
var PLACED_TONES = ["toneCalendar", "toneDiskWrite", "toneInput"];
var TONE_CANDIDATES = ["accent_bright"].concat(EXTRACTED, ["accent_alt_bright", "border_active_bright", "selection"]);

// Which role each module's tone comes from. Distinct colours are ordered by farthest-point
// selection from the primary accent (each next one is the farthest from all picked so far),
// then dealt out so that neighbours on the bar never share a colour. Computed from the target
// palette only, so a wallpaper transition never reshuffles tones halfway.
function tonePlan(c) {
    const r = {}, backdrops = backdropsOf(c);
    for (const name of TONE_CANDIDATES) r[name] = readableAccent(c.roles[name], c.roles.foreground, backdrops);
    const chroma = name => { const lab = oklab(r[name]); return Math.hypot(lab[1], lab[2]); };
    // The extracted colours as they are (no chroma added, so the bar matches every other consumer),
    // less the grey ones, which would read as switched off, and near-repeats.
    const pool = [];
    for (const name of TONE_CANDIDATES)
        if (chroma(name) >= .02 && pool.every(other => distance(r[name], r[other]) >= .04)) pool.push(name);
    if (!pool.length) pool.push("accent_bright");
    const plan = {order: pool.slice()};
    // Dealt along the bar: each control takes the tone farthest from the one beside it, the tones
    // used least first, so no two neighbours share a colour while the pool lasts.
    function deal(run, beside) {
        const used = {};
        let prev = beside;
        for (const slot of run) {
            let best = pool[0], score = -1e9;
            for (const name of pool) {
                const s = (prev ? distance(r[name], prev) : 1) - .06 * (used[name] || 0);
                if (s > score) { best = name; score = s; }
            }
            used[best] = (used[best] || 0) + 1;
            plan[slot] = best;
            prev = r[best];
        }
    }
    // The left island from the workspace capsule (the primary accent) outwards; the right one from
    // now playing inwards, in the order its controls sit.
    deal(METRIC_TONES.slice().reverse(), readableAccent(c.roles.accent, c.roles.foreground, backdrops));
    deal(["toneMedia", "toneInput", "toneAudio", "toneConnectivity", "toneBattery", "toneNotifications", "tonePower"], null);
    // The clock's colon stands alone: the most colourful tone.
    plan.toneCalendar = pool.reduce((best, name) => chroma(name) > chroma(best) ? name : best, pool[0]);
    // The disk's write series: the tone farthest from the disk's own.
    plan.toneDiskWrite = pool.reduce((best, name) => distance(r[name], r[plan.toneDisk]) > distance(r[best], r[plan.toneDisk]) ? name : best, pool[0]);
    return plan;
}

// The UI host's presentation colours (Theme.palette.<name>) from the semantic roles and glass
// policy. Every role is used somewhere; none gains chroma it did not have. Status colours are
// the status roles themselves and mean status only.
function presentation(c, plan) {
    const r = c.roles, g = c.glass;
    const clamp = (v, lo, hi) => Math.max(lo, Math.min(hi, v));
    const result = {
        text: r.foreground, muted: mix(r.foreground_muted, r.foreground, .70), bright: r.foreground_bright,
        // Each accent has one meaning: primary = on/selected, highlight = noteworthy content,
        // focus = keyboard focus, selectionFill = the row in use.
        primary: r.accent_bright, highlight: r.accent_alt_bright,
        focus: r.border_active, selectionFill: r.selection, onSelection: r.on_selection, onAccent: r.on_accent,
        // Glass: translucent enough for the compositor blur to show, with a faint accent edge.
        edge: alpha(mix(r.border, r.accent, .25), .30),
        bar: glassOf(c).bar, popup: glassOf(c).popup,
        // Layers inside a sheet: cards and raised cards (hover, inputs).
        card: alpha(r.surface, .55), cardRaised: alpha(r.surface_alt, .75),
        shadow: alpha(r.shadow, .55),
        success: r.success, warning: r.warning, critical: r.error,
        successBright: r.success_bright, warningBright: r.warning_bright, criticalBright: r.error_bright,
        info: r.info, infoBright: r.info_bright, onCritical: r.on_error
    };
    const backdrops = backdropsOf(c);
    // Module tones (Palette.tonePlan): each module's own colour from the extracted palette.
    const tones = plan || tonePlan(c);
    for (const name of METRIC_TONES.concat(CONTROL_TONES, PLACED_TONES)) result[name] = r[tones[name]];
    for (const name of ["primary", "highlight", "focus"].concat(METRIC_TONES, CONTROL_TONES, PLACED_TONES))
        result[name] = readableAccent(result[name], result.text, backdrops);
    return result;
}

// Names Theme.palette exposes (and the theme inspection reports).
var PRESENTATION = ["text", "muted", "bright", "primary", "highlight", "focus",
    "selectionFill", "onSelection", "onAccent", "edge", "bar", "popup", "card", "cardRaised", "shadow",
    "success", "warning", "critical", "successBright", "warningBright", "criticalBright",
    "info", "infoBright", "onCritical"].concat(METRIC_TONES, CONTROL_TONES, PLACED_TONES);
