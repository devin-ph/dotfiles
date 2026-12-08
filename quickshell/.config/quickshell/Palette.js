.pragma library

// The UI host reads only the palette output (theme-generated/palette.json, written by
// theme-update): polarity, brightness, swatches, semantic palette roles, surface policy,
// legacy glass alphas, and the transition clock {start (epoch ms or null), duration_ms, bezier}
// (ADR-0003, DESIGN.md §2–3).

var ROLES = ["background", "background_alt", "surface", "surface_alt",
    "foreground", "foreground_muted", "foreground_bright",
    "accent", "accent_bright", "accent_alt", "accent_alt_bright",
    "border", "border_active", "border_active_bright", "selection",
    "success", "success_bright", "warning", "warning_bright",
    "error", "error_bright", "info", "info_bright",
    "on_accent", "on_selection", "on_error", "shadow"];
// Full on_* ink roles introduced with bidirectional polarity (DESIGN.md §2.2).
// Optional for older cached palette.json files: missing entries fall back to on_accent.
var OPTIONAL_ON_ROLES = ["on_accent_alt", "on_warning", "on_success", "on_info"];
// Wallust's distinct raw colours, readable but otherwise untouched (palette-interpreter.py).
// Optional: an older palette output without them falls back to its accent roles.
var EXTRACTED = ["extracted_1", "extracted_2", "extracted_3", "extracted_4", "extracted_5", "extracted_6"];
var EXTRACTED_FALLBACK = ["accent", "accent_alt", "border_active", "selection", "accent_bright", "accent_alt_bright"];
var ALL_ROLES = ROLES.concat(OPTIONAL_ON_ROLES, EXTRACTED);
var GLASS = ["bg_alpha", "surface_alpha", "popup_alpha"];
var SURFACE_KEYS = ["washi_alpha", "veil_alpha", "grain_opacity", "scrim_alpha",
    "shadow_alpha", "border_alpha", "border_active_alpha"];

// Neutral Sumi Washi fallback shown only while no palette output has ever been read.
var FALLBACK = {
    polarity: "dark",
    isLight: false,
    brightness: 0.30,
    swatches: ["#a9b4ba", "#b4aea9", "#8fba8f", "#7fb2e0"],
    roles: {
        background: "#16171a", background_alt: "#1c1d20", surface: "#232427", surface_alt: "#2a2b2e",
        foreground: "#f0f0f0", foreground_muted: "#a8a8a8", foreground_bright: "#ffffff",
        accent: "#a9b4ba", accent_bright: "#c0cace", accent_alt: "#b4aea9", accent_alt_bright: "#cac4bf",
        border: "#4a4b4e", border_active: "#c0cace", border_active_bright: "#dce4e8", selection: "#a9b4ba",
        success: "#8fba8f", success_bright: "#a8d4a8", warning: "#d9a35f", warning_bright: "#f2bc78",
        error: "#e68f8f", error_bright: "#ffa9a9", info: "#7fb2e0", info_bright: "#99ccfa",
        on_accent: "#111214", on_accent_alt: "#111214", on_selection: "#111214",
        on_error: "#1a0d0d", on_warning: "#1a150b", on_success: "#0f190f", on_info: "#0d161f",
        shadow: "#020203"
    },
    surface: {
        washi_alpha: 0.90, veil_alpha: 0.80, grain_opacity: 0.028,
        scrim_alpha: 0.36, shadow_alpha: 0.42, border_alpha: 0.18, border_active_alpha: 0.44
    },
    glass: {bg_alpha: 0.80, surface_alpha: 0.85, popup_alpha: 0.90}
};

function rgba(r, g, b, a) {
    if (typeof Qt !== "undefined" && Qt && typeof Qt.rgba === "function")
        return Qt.rgba(r, g, b, a);
    return {r: r, g: g, b: b, a: a};
}

function color(value) {
    if (!/^#[0-9a-f]{6}$/i.test(value || "")) throw new Error("Invalid semantic color");
    return rgba(parseInt(value.slice(1, 3), 16) / 255,
                parseInt(value.slice(3, 5), 16) / 255,
                parseInt(value.slice(5, 7), 16) / 255, 1);
}

function asColor(value) {
    if (typeof value === "string") return color(value);
    if (value && typeof value === "object" && typeof value.r === "number")
        return rgba(value.r, value.g, value.b, typeof value.a === "number" ? value.a : 1);
    throw new Error("Invalid color value");
}

function finite(value) { return typeof value === "number" && isFinite(value); }
function clamp01(value) { return Math.max(0, Math.min(1, value)); }

function defaultSurface(isLight, glass) {
    const g = glass || {};
    return {
        washi_alpha: finite(g.popup_alpha) ? g.popup_alpha : (isLight ? 0.84 : 0.90),
        veil_alpha: finite(g.bg_alpha) ? g.bg_alpha : (isLight ? 0.74 : 0.80),
        grain_opacity: isLight ? 0.035 : 0.028,
        scrim_alpha: isLight ? 0.44 : 0.36,
        shadow_alpha: isLight ? 0.16 : 0.42,
        border_alpha: isLight ? 0.22 : 0.18,
        border_active_alpha: isLight ? 0.48 : 0.44
    };
}

// Parses and checks a palette output. Throws on anything incomplete; the caller keeps the
// last good palette. Returns {polarity, isLight, brightness, swatches, roles, surface, glass, transition}.
function read(text) {
    let document;
    try { document = JSON.parse(text); } catch (e) { throw new Error("Palette output is not JSON"); }
    if (!document || typeof document !== "object") throw new Error("Palette output is not an object");

    const roles = {}, glass = {}, surface = {}, clock = document.transition;
    for (const name of ROLES) {
        const value = document.roles ? document.roles[name] : undefined;
        if (!/^#[0-9a-f]{6}$/i.test(value || "")) throw new Error("Missing or invalid role: " + name);
        roles[name] = value.toLowerCase();
    }
    for (const name of OPTIONAL_ON_ROLES) {
        const value = document.roles ? document.roles[name] : undefined;
        roles[name] = /^#[0-9a-f]{6}$/i.test(value || "") ? value.toLowerCase() : roles.on_accent;
    }
    EXTRACTED.forEach((name, i) => {
        const value = document.roles ? document.roles[name] : undefined;
        roles[name] = /^#[0-9a-f]{6}$/i.test(value || "") ? value.toLowerCase() : roles[EXTRACTED_FALLBACK[i]];
    });

    // Polarity: explicit field or inferred from background luminance for older caches.
    const rawPolarity = typeof document.polarity === "string" ? document.polarity.toLowerCase() : "";
    const polarity = (rawPolarity === "light" || rawPolarity === "dark")
        ? rawPolarity
        : (luminance(color(roles.background)) >= 0.35 ? "light" : "dark");
    const isLight = polarity === "light";
    const brightness = finite(document.brightness) ? clamp01(document.brightness) : (isLight ? 0.72 : 0.32);

    // Swatches: 4-5 extracted hue drops, with safe fallback for older caches.
    const rawSwatches = Array.isArray(document.swatches)
        ? document.swatches.filter(v => /^#[0-9a-f]{6}$/i.test(v || "")).map(v => v.toLowerCase())
        : [];
    const swatches = rawSwatches.length
        ? rawSwatches
        : [roles.accent, roles.accent_alt, roles.selection, roles.border_active];

    // Surface policy: prefer document.surface, fall back to document.glass, then polarity defaults.
    const srcSurface = (document.surface && typeof document.surface === "object") ? document.surface : {};
    const srcGlass = (document.glass && typeof document.glass === "object") ? document.glass : {};
    const defaults = defaultSurface(isLight, srcGlass);
    for (const key of SURFACE_KEYS) {
        const candidate = finite(srcSurface[key]) ? srcSurface[key]
            : finite(srcGlass[key]) ? srcGlass[key] : defaults[key];
        if (!finite(candidate) || candidate < 0 || candidate > 1)
            throw new Error("Invalid surface policy value: " + key);
        surface[key] = candidate;
    }

    // Legacy glass alphas: read from document.glass or derive cleanly from surface policy.
    const glassDefaults = {
        bg_alpha: surface.veil_alpha,
        surface_alpha: (surface.veil_alpha + surface.washi_alpha) * 0.5,
        popup_alpha: surface.washi_alpha
    };
    for (const key of GLASS) {
        const value = finite(srcGlass[key]) ? srcGlass[key] : glassDefaults[key];
        if (!finite(value) || value < 0 || value > 1)
            throw new Error("Missing or invalid glass alpha: " + key);
        glass[key] = value;
    }

    if (!clock || typeof clock !== "object") throw new Error("Missing transition clock");
    if (clock.start !== null && !finite(clock.start)) throw new Error("Invalid transition start");
    if (!finite(clock.duration_ms) || clock.duration_ms < 0) throw new Error("Invalid transition duration");
    const bezier = clock.bezier;
    if (!Array.isArray(bezier) || bezier.length !== 4 || !bezier.every(finite)
            || bezier[0] < 0 || bezier[0] > 1 || bezier[2] < 0 || bezier[2] > 1)
        throw new Error("Invalid transition easing");

    return {
        polarity: polarity,
        isLight: isLight,
        brightness: brightness,
        swatches: swatches,
        roles: roles,
        surface: surface,
        glass: glass,
        transition: {start: clock.start, duration: clock.duration_ms, bezier: bezier}
    };
}

// Milliseconds left on the transition clock at `now`, so a late file still finishes with the
// wallpaper. A preview (start null) or generate-only (duration 0) has no animation.
function remaining(transition, now) {
    if (transition.start === null || transition.duration <= 0) return 0;
    return Math.max(0, Math.min(transition.duration, transition.start + transition.duration - now));
}

// Builds a live colour bundle from a read() result (or FALLBACK).
function colors(palette) {
    const roles = {};
    for (const name of ROLES) roles[name] = color(palette.roles[name]);
    for (const name of OPTIONAL_ON_ROLES) roles[name] = color(palette.roles[name] || palette.roles.on_accent);
    EXTRACTED.forEach((name, i) => {
        roles[name] = color(palette.roles[name] || palette.roles[EXTRACTED_FALLBACK[i]]);
    });
    const isLight = palette.polarity ? palette.polarity === "light" : !!palette.isLight;
    const polarity = isLight ? "light" : "dark";
    const glass = Object.assign({}, palette.glass || {});
    const surface = Object.assign(defaultSurface(isLight, glass), palette.surface || {});
    const swatches = Array.isArray(palette.swatches) && palette.swatches.length
        ? palette.swatches.slice()
        : [palette.roles.accent, palette.roles.accent_alt, palette.roles.selection, palette.roles.border_active];
    return {
        polarity: polarity,
        isLight: isLight,
        brightness: finite(palette.brightness) ? palette.brightness : (isLight ? 0.72 : 0.32),
        swatches: swatches,
        roles: roles,
        surface: surface,
        glass: glass
    };
}

function alpha(c, opacity) {
    const col = asColor(c);
    return rgba(col.r, col.g, col.b, opacity);
}

// sRGB <-> OKLab (Björn Ottosson) for perceptual blending and Light<->Dark transitions.
function linearize(v) {
    v = clamp01(v);
    return v <= 0.04045 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
}
function encodeSrgb(v) {
    v = clamp01(v);
    return v <= 0.0031308 ? 12.92 * v : 1.055 * Math.pow(v, 1 / 2.4) - 0.055;
}

function oklab(c) {
    const col = asColor(c);
    const r = linearize(col.r), g = linearize(col.g), b = linearize(col.b);
    const l = Math.cbrt(0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b);
    const m = Math.cbrt(0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b);
    const s = Math.cbrt(0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b);
    return [
        0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
        1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
        0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
    ];
}

function fromOklab(L, A, B) {
    const l_ = L + 0.3963377774 * A + 0.2158037573 * B;
    const m_ = L - 0.1055613458 * A - 0.0638541728 * B;
    const s_ = L - 0.0894841775 * A - 1.2914855480 * B;
    const l = l_ * l_ * l_, m = m_ * m_ * m_, s = s_ * s_ * s_;
    return [
        4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
        -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
        -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
    ];
}

// Maps OKLab (L, A, B) into sRGB gamut, preserving lightness and hue via binary search on chroma.
function fromOklabSrgb(L, A, B, alphaVal) {
    const aOut = alphaVal === undefined ? 1 : clamp01(alphaVal);
    L = clamp01(L);
    const rgb = fromOklab(L, A, B);
    if (rgb[0] >= -1e-4 && rgb[0] <= 1 + 1e-4 &&
        rgb[1] >= -1e-4 && rgb[1] <= 1 + 1e-4 &&
        rgb[2] >= -1e-4 && rgb[2] <= 1 + 1e-4) {
        return rgba(encodeSrgb(rgb[0]), encodeSrgb(rgb[1]), encodeSrgb(rgb[2]), aOut);
    }
    const C = Math.hypot(A, B);
    if (C <= 1e-7) return rgba(encodeSrgb(rgb[0]), encodeSrgb(rgb[1]), encodeSrgb(rgb[2]), aOut);
    const cosH = A / C, sinH = B / C;
    let lo = 0, hi = C;
    for (let i = 0; i < 16; ++i) {
        const mid = (lo + hi) * 0.5;
        const cand = fromOklab(L, mid * cosH, mid * sinH);
        if (cand[0] >= 0 && cand[0] <= 1 && cand[1] >= 0 && cand[1] <= 1 && cand[2] >= 0 && cand[2] <= 1)
            lo = mid;
        else
            hi = mid;
    }
    const mapped = fromOklab(L, lo * cosH, lo * sinH);
    return rgba(encodeSrgb(mapped[0]), encodeSrgb(mapped[1]), encodeSrgb(mapped[2]), aOut);
}

// sRGB colour for OKLCH, reducing chroma at fixed L and hue until it fits the gamut.
function oklch(L, C, h) {
    const chroma = Math.max(0, C);
    return fromOklabSrgb(L, chroma * Math.cos(h), chroma * Math.sin(h), 1);
}

// Perceptual OKLab interpolation between two single colours (DESIGN.md §2.3).
function mixOklab(a, b, amount) {
    const ca = asColor(a), cb = asColor(b);
    const t = clamp01(amount);
    if (t <= 0) return ca;
    if (t >= 1) return cb;
    const la = oklab(ca), lb = oklab(cb);
    return fromOklabSrgb(
        la[0] + (lb[0] - la[0]) * t,
        la[1] + (lb[1] - la[1]) * t,
        la[2] + (lb[2] - la[2]) * t,
        ca.a + (cb.a - ca.a) * t
    );
}

function mix(a, b, amount) {
    return mixOklab(a, b, amount);
}

// OKLab blend: works on both full palette bundles (colors() objects) and individual colours.
// Light <-> Dark transitions glide smoothly through warm paper tones with monotonic L.
function blend(from, to, progress) {
    const t = clamp01(progress);
    if (from && to && typeof from === "object" && typeof to === "object" && from.roles && to.roles) {
        if (t <= 0) return from;
        if (t >= 1) return to;
        const roles = {}, surface = {}, glass = {};
        for (const name of ALL_ROLES) roles[name] = mixOklab(from.roles[name], to.roles[name], t);
        for (const key of SURFACE_KEYS)
            surface[key] = from.surface[key] + (to.surface[key] - from.surface[key]) * t;
        for (const key of GLASS)
            glass[key] = from.glass[key] + (to.glass[key] - from.glass[key]) * t;
        const isLight = t < 0.5 ? from.isLight : to.isLight;
        return {
            polarity: isLight ? "light" : "dark",
            isLight: isLight,
            brightness: from.brightness + (to.brightness - from.brightness) * t,
            swatches: t < 0.5 ? from.swatches : to.swatches,
            roles: roles,
            surface: surface,
            glass: glass
        };
    }
    return mixOklab(from, to, t);
}

// WCAG relative luminance & contrast ratio.
function luminance(c) {
    const col = asColor(c);
    return 0.2126 * linearize(col.r) + 0.7152 * linearize(col.g) + 0.0722 * linearize(col.b);
}
function contrast(a, b) {
    const x = luminance(a), y = luminance(b);
    return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05);
}

// Bidirectional readableAccent(color, bg, polarity[, minContrast]):
// - Dark polarity: lifts OKLCH lightness L upward until >= 4.5:1 against all ground(s).
// - Light polarity: darkens OKLCH lightness L downward until >= 4.5:1 against all ground(s).
// Preserves hue and maximum sRGB-feasible chroma.
// Also supports legacy 3-arg signature readableAccent(accent, foreground, surfacesArray).
function readableAccent(accent, bgOrFg, polarityOrSurfaces, minContrast) {
    const col = asColor(accent);
    let grounds, fallbackFg = null, isLight;
    const targetContrast = finite(minContrast) ? minContrast : 4.5;

    if (Array.isArray(polarityOrSurfaces)) {
        // Legacy call: readableAccent(accent, foreground, surfaces)
        fallbackFg = asColor(bgOrFg);
        grounds = polarityOrSurfaces.map(asColor);
        const avgLum = grounds.reduce((acc, g) => acc + luminance(g), 0) / Math.max(1, grounds.length);
        isLight = avgLum >= 0.35;
    } else {
        grounds = Array.isArray(bgOrFg) ? bgOrFg.map(asColor) : [asColor(bgOrFg)];
        if (polarityOrSurfaces === "light" || polarityOrSurfaces === true) isLight = true;
        else if (polarityOrSurfaces === "dark" || polarityOrSurfaces === false) isLight = false;
        else {
            const avgLum = grounds.reduce((acc, g) => acc + luminance(g), 0) / Math.max(1, grounds.length);
            isLight = avgLum >= 0.35;
        }
    }

    const passes = candidate => grounds.every(g => contrast(candidate, g) >= targetContrast);
    const lab = oklab(col);
    const C = Math.hypot(lab[1], lab[2]);
    const h = Math.atan2(lab[2], lab[1]);

    // Keep unchanged if already readable AND on the polarity-appropriate side of the ground.
    const colLum = luminance(col);
    const avgGroundLum = grounds.reduce((acc, g) => acc + luminance(g), 0) / Math.max(1, grounds.length);
    const rightSide = isLight ? (colLum < avgGroundLum) : (colLum > avgGroundLum);
    if (rightSide && passes(col)) return col;

    if (isLight) {
        // Darken OKLCH L downward from current lightness until >= targetContrast.
        const startL = Math.min(lab[0], 0.96);
        let hi = startL, lo = 0.0;
        const darkExtreme = oklch(0.0, C, h);
        if (passes(darkExtreme)) {
            // Find the highest L in [0, startL] that satisfies contrast (minimum lightness shift).
            for (let i = 0; i < 18; ++i) {
                const mid = (lo + hi) * 0.5;
                if (passes(oklch(mid, C, h))) lo = mid;
                else hi = mid;
            }
            const candidate = oklch(lo, C, h);
            if (passes(candidate)) return candidate;
            return darkExtreme;
        }
    } else {
        // Lift OKLCH L upward from current lightness until >= targetContrast.
        const startL = Math.max(lab[0], 0.04);
        let lo = startL, hi = 1.0;
        const lightExtreme = oklch(1.0, C, h);
        if (passes(lightExtreme)) {
            // Find the lowest L in [startL, 1] that satisfies contrast (minimum lightness shift).
            for (let i = 0; i < 18; ++i) {
                const mid = (lo + hi) * 0.5;
                if (passes(oklch(mid, C, h))) hi = mid;
                else lo = mid;
            }
            const candidate = oklch(hi, C, h);
            if (passes(candidate)) return candidate;
            return lightExtreme;
        }
    }

    if (fallbackFg && passes(fallbackFg)) return fallbackFg;
    const black = rgba(0, 0, 0, 1), white = rgba(1, 1, 1, 1);
    const minBlack = Math.min.apply(null, grounds.map(g => contrast(black, g)));
    const minWhite = Math.min.apply(null, grounds.map(g => contrast(white, g)));
    return minBlack >= minWhite ? black : white;
}

// Perceptual distance between two tones in OKLab.
function distance(a, b) {
    const x = oklab(a), y = oklab(b);
    return Math.hypot((x[0] - y[0]) * 0.5, x[1] - y[1], x[2] - y[2]);
}

// The two tactile paper materials (DESIGN.md §3.1): Washi surface and Shoji veil.
function materialsOf(c) {
    const r = c.roles, s = c.surface;
    const veilBase = mixOklab(r.background, r.surface, 0.25);
    const washiBase = mixOklab(r.background, r.surface, 0.45);
    return {
        bar: alpha(veilBase, s.veil_alpha),
        veil: alpha(veilBase, s.veil_alpha),
        popup: alpha(washiBase, s.washi_alpha),
        washi: alpha(washiBase, s.washi_alpha)
    };
}

// Polarity-realistic surface grounds for ensuring every UI ink meets >= 4.5:1.
function backdropsOf(c) {
    const r = c.roles, mat = materialsOf(c);
    // Representative wallpaper luminance behind translucent Shoji/Washi (bright in Light, dark in Dark).
    const wp = c.isLight ? 0.86 : 0.16;
    const composite = surface => rgba(
        surface.r * surface.a + wp * (1 - surface.a),
        surface.g * surface.a + wp * (1 - surface.a),
        surface.b * surface.a + wp * (1 - surface.a),
        1
    );
    return [r.background, r.surface, r.surface_alt, composite(mat.veil), composite(mat.washi)];
}

// Legacy module-tone names preserved for pre-Layer-5 callers under Restrained Ink Harmony:
// all modules share calm primary/secondary mineral ink rather than per-module rainbow colours.
var METRIC_TONES = ["toneCpu", "toneGpu", "toneMemory", "toneDisk"];
var CONTROL_TONES = ["toneNotifications", "toneMedia", "toneAudio", "toneConnectivity", "toneBattery", "tonePower"];
var PLACED_TONES = ["toneCalendar", "toneDiskWrite", "toneInput"];

function tonePlan(c) {
    const plan = {order: ["accent", "accent_alt"]};
    for (const slot of METRIC_TONES.concat(CONTROL_TONES, PLACED_TONES))
        plan[slot] = slot === "toneDiskWrite" ? "accent_alt" : "accent";
    return plan;
}

// The UI host's presentation colours (Theme.palette.<name>) from semantic roles & surface policy.
// Restrained Ink Harmony (DESIGN.md §2.3): resting controls stay neutral ink; active/selected
// use primary/highlight mineral accents; status colours are strictly for status roles.
function presentation(c, plan) {
    const r = c.roles, s = c.surface, isLight = !!c.isLight;
    const mat = materialsOf(c);
    const grounds = backdropsOf(c);
    const polarity = isLight ? "light" : "dark";

    const primary = readableAccent(r.accent, grounds, polarity, 4.5);
    const highlight = readableAccent(r.accent_alt, grounds, polarity, 4.5);
    const focus = readableAccent(r.border_active, grounds, polarity, 4.5);

    const result = {
        bg: r.background,
        bgAlt: r.background_alt,
        surface: r.surface,
        surfaceAlt: r.surface_alt,
        text: r.foreground,
        muted: r.foreground_muted,
        bright: r.foreground_bright,
        foregroundBright: r.foreground_bright,
        // Restrained mineral accents: primary = on/selected, highlight = secondary accent,
        // focus = keyboard focus, selectionFill = active wash/fill.
        primary: primary,
        highlight: highlight,
        focus: focus,
        selectionFill: r.selection,
        onSelection: r.on_selection,
        onAccent: r.on_accent,
        onAccentAlt: r.on_accent_alt,
        onError: r.on_error,
        onWarningFill: r.on_warning,
        onSuccessFill: r.on_success,
        onInfoFill: r.on_info,
        onCriticalFill: r.on_error,
        // Materials & edges (DESIGN.md §3.1-3.2).
        edge: alpha(mixOklab(r.border, r.accent, 0.12), s.border_alpha),
        edgeActive: alpha(r.border_active, s.border_active_alpha),
        divider: alpha(r.foreground, 0.06),
        bar: mat.bar,
        veil: mat.veil,
        popup: mat.popup,
        washi: mat.washi,
        // Quiet tonal steps inside sheets (no heavy borders).
        card: alpha(r.surface, isLight ? 0.88 : 0.65),
        cardRaised: alpha(r.surface_alt, isLight ? 0.88 : 0.80),
        shadow: alpha(r.shadow, s.shadow_alpha),
        scrim: alpha(isLight ? r.background : r.shadow, s.scrim_alpha),
        // Status roles (status only).
        success: r.success, warning: r.warning, critical: r.error,
        successBright: r.success_bright, warningBright: r.warning_bright, criticalBright: r.error_bright,
        info: r.info, infoBright: r.info_bright
    };

    // Restrained Ink Harmony tones for pre-Layer-5 module callers.
    for (const name of METRIC_TONES.concat(CONTROL_TONES, PLACED_TONES))
        result[name] = name === "toneDiskWrite" ? highlight : primary;

    return result;
}

// Names Theme.palette exposes (and the theme inspection reports).
var PRESENTATION = [
    "bg", "bgAlt", "surface", "surfaceAlt",
    "text", "muted", "bright", "foregroundBright",
    "primary", "highlight", "focus", "selectionFill",
    "onSelection", "onAccent", "onAccentAlt", "onError",
    "onWarningFill", "onSuccessFill", "onInfoFill", "onCriticalFill",
    "edge", "edgeActive", "divider", "bar", "veil", "popup", "washi",
    "card", "cardRaised", "shadow", "scrim",
    "success", "warning", "critical", "successBright", "warningBright", "criticalBright",
    "info", "infoBright"
].concat(METRIC_TONES, CONTROL_TONES, PLACED_TONES);
