/* Bidirectional OKLCH Palette Interpreter & OKLab Colour Engine
 * Mirrors docs/DESIGN.md and theme/.local/bin/palette-interpreter.py (ADR-0001, ADR-0012, ADR-0013).
 * Exposed on window.WashiOKLCH so the Visual Board runs cleanly directly via file:// without a server.
 */
(function (global) {
  'use strict';

const MIN_CONTRAST = 4.5;
const CONTRAST_TARGET = 4.56;
const MIN_SELECTION_CONTRAST = 3.05;
const MIN_ACCENT_DISTANCE = 0.085;
const FAMILY_MIN_C = 0.04;
const TINT_MIN_C = 0.015;
const FAMILY_SPAN = 25.0;
const FAMILY_MIN_SHARE = 0.005;
const FAMILY_MAX_C = 0.20;
const FULL_C = 0.16;
const SEED_MIN_SHARE = 0.02;
const SEED_DETAIL_C = 0.05;
const ANALOGOUS = 30.0;
const STATUS_ANCHORS = [
  ['error', 25.0],
  ['warning', 80.0],
  ['success', 145.0],
  ['info', 235.0],
];
const STATUS_WINDOW = 20.0;
const STATUS_PULL = 12.0;
const STATUS_MIN_C = 0.10;
const STATUS_MAX_C = 0.17;
const STATUS_TAKEN = 8.0;

// -- Colour Space Conversions ---------------------------------------------------------------

function hexToRgb(hex) {
  const s = hex.replace('#', '');
  return [
    parseInt(s.slice(0, 2), 16),
    parseInt(s.slice(2, 4), 16),
    parseInt(s.slice(4, 6), 16),
  ];
}

function rgbToHex([r, g, b]) {
  const c = (v) => Math.max(0, Math.min(255, Math.round(v))).toString(16).padStart(2, '0');
  return `#${c(r)}${c(g)}${c(b)}`;
}

function hexToRgbStr(hex) {
  return hexToRgb(hex).join(', ');
}

function toLinear(c) {
  c /= 255;
  return c <= 0.04045 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
}

function fromLinear(c) {
  const v = c <= 0.0031308 ? 12.92 * c : 1.055 * Math.pow(c, 1 / 2.4) - 0.055;
  return v * 255;
}

function rgbToOklab([r, g, b]) {
  const lr = toLinear(r), lg = toLinear(g), lb = toLinear(b);
  const l = Math.cbrt(0.4122214708 * lr + 0.5363325363 * lg + 0.0514459929 * lb);
  const m = Math.cbrt(0.2119034982 * lr + 0.6806995451 * lg + 0.1073969566 * lb);
  const s = Math.cbrt(0.0883024619 * lr + 0.2817188376 * lg + 0.6299787005 * lb);
  return [
    0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
    1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
    0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s,
  ];
}

function hexToOklab(hex) {
  return rgbToOklab(hexToRgb(hex));
}

function oklabToLinearRgb(L, a, b) {
  const l = Math.pow(L + 0.3963377774 * a + 0.2158037573 * b, 3);
  const m = Math.pow(L - 0.1055613458 * a - 0.0638541728 * b, 3);
  const s = Math.pow(L - 0.0894841775 * a - 1.2914855480 * b, 3);
  return [
    +4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
    -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
    -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s,
  ];
}

function oklabToLch([L, a, b]) {
  return [L, Math.hypot(a, b), ((Math.atan2(b, a) * 180) / Math.PI + 360) % 360];
}

function hexToOklch(hex) {
  return oklabToLch(hexToOklab(hex));
}

function oklchToHex(L, C, h) {
  L = Math.max(0, Math.min(1, L));
  C = Math.max(0, C);
  const rad = (h * Math.PI) / 180;
  const cos = Math.cos(rad), sin = Math.sin(rad);
  const inside = (rgb) => rgb.every((v) => v >= -1e-5 && v <= 1 + 1e-5);
  let rgb = oklabToLinearRgb(L, C * cos, C * sin);
  if (!inside(rgb)) {
    let lo = 0, hi = C;
    for (let i = 0; i < 24; i++) {
      const mid = (lo + hi) * 0.5;
      if (inside(oklabToLinearRgb(L, mid * cos, mid * sin))) lo = mid;
      else hi = mid;
    }
    rgb = oklabToLinearRgb(L, lo * cos, lo * sin);
  }
  return rgbToHex(rgb.map((v) => fromLinear(Math.max(0, Math.min(1, v)))));
}

function mixOklab(hexA, hexB, t) {
  const a = hexToOklab(hexA), b = hexToOklab(hexB);
  const L = a[0] + (b[0] - a[0]) * t;
  const A = a[1] + (b[1] - a[1]) * t;
  const B = a[2] + (b[2] - a[2]) * t;
  return oklchToHex(L, Math.hypot(A, B), ((Math.atan2(B, A) * 180) / Math.PI + 360) % 360);
}

function deltaE(hexA, hexB) {
  const a = hexToOklab(hexA), b = hexToOklab(hexB);
  return Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]);
}

function hueOffset(h, toward) {
  return ((toward - h + 540) % 360) - 180;
}

function luminance(hex) {
  const [r, g, b] = hexToRgb(hex).map(toLinear);
  return 0.2126 * r + 0.7152 * g + 0.0722 * b;
}

function contrastRatio(hexA, hexB) {
  const la = luminance(hexA), lb = luminance(hexB);
  const hi = Math.max(la, lb), lo = Math.min(la, lb);
  return (hi + 0.05) / (lo + 0.05);
}

// -- Bidirectional Contrast Solvers ---------------------------------------------------------

function solveContrast(hex, grounds, polarity, target = CONTRAST_TARGET) {
  if (grounds.every((g) => contrastRatio(hex, g) >= target)) return hex;
  const [L, C, h] = hexToOklch(hex);
  if (polarity === 'dark') {
    let lo = L, hi = 1.0;
    for (let i = 0; i < 24; i++) {
      const mid = (lo + hi) * 0.5;
      if (grounds.every((g) => contrastRatio(oklchToHex(mid, C, h), g) >= target)) hi = mid;
      else lo = mid;
    }
    const found = oklchToHex(hi, C, h);
    return grounds.every((g) => contrastRatio(found, g) >= target) ? found : '#f5f4f0';
  } else {
    let lo = 0.0, hi = L;
    for (let i = 0; i < 24; i++) {
      const mid = (lo + hi) * 0.5;
      if (grounds.every((g) => contrastRatio(oklchToHex(mid, C, h), g) >= target)) lo = mid;
      else hi = mid;
    }
    const found = oklchToHex(lo, C, h);
    return grounds.every((g) => contrastRatio(found, g) >= target) ? found : '#1a1917';
  }
}

function inkOn(ground) {
  const [, C, h] = hexToOklch(ground);
  const dark = [0.20, 0.14, 0.08].map((L) => oklchToHex(L, Math.min(C, 0.025), h)).concat(['#000000']);
  const light = [0.96, 0.98].map((L) => oklchToHex(L, Math.min(C, 0.015), h)).concat(['#ffffff']);
  const preferDark = contrastRatio('#000000', ground) >= contrastRatio('#ffffff', ground);
  for (const cand of preferDark ? dark.concat(light) : light.concat(dark)) {
    if (contrastRatio(cand, ground) >= CONTRAST_TARGET) return cand;
  }
  return preferDark ? '#000000' : '#ffffff';
}

function emphasise(hex, grounds, polarity) {
  const [L, C, h] = hexToOklch(hex);
  const nextL = polarity === 'dark' ? Math.min(L + 0.07, 0.94) : Math.max(L - 0.07, 0.22);
  return solveContrast(oklchToHex(nextL, C, h), grounds, polarity);
}

// -- Wallpaper Pixel Analysis (Browser Canvas) ----------------------------------------------

function circularMean(pairs) {
  let x = 0, y = 0;
  for (const [w, h] of pairs) {
    const r = (h * Math.PI) / 180;
    x += w * Math.cos(r);
    y += w * Math.sin(r);
  }
  return ((Math.atan2(y, x) * 180) / Math.PI + 360) % 360;
}

function weightedQuantile(pairs, q) {
  const sorted = pairs.slice().sort((a, b) => a[1] - b[1]);
  const total = sorted.reduce((s, p) => s + p[0], 0);
  let run = 0;
  for (const [w, v] of sorted) {
    run += w;
    if (run >= q * total) return v;
  }
  return sorted[sorted.length - 1][1];
}

function clusterFamilies(px, minC = FAMILY_MIN_C) {
  const groups = [];
  const filtered = px.filter((p) => p[2] >= minC).sort((a, b) => b[0] - a[0]);
  for (const p of filtered) {
    let placed = false;
    for (const g of groups) {
      if (Math.abs(hueOffset(p[3], g.h)) <= FAMILY_SPAN) {
        g.px.push(p);
        placed = true;
        break;
      }
    }
    if (!placed) groups.push({ h: p[3], px: [p] });
  }
  for (let pass = 0; pass < 3; pass++) {
    for (const g of groups) {
      g.h = circularMean(g.px.map((p) => [p[0] * p[2], p[3]]));
    }
    groups.sort((a, b) => b.px.reduce((s, p) => s + p[0], 0) - a.px.reduce((s, p) => s + p[0], 0));
    const merged = [];
    for (const g of groups) {
      const other = merged.find((o) => Math.abs(hueOffset(g.h, o.h)) <= FAMILY_SPAN);
      if (other) other.px.push(...g.px);
      else merged.push(g);
    }
    groups.length = 0;
    groups.push(...merged);
  }
  const found = [];
  for (const g of groups) {
    const share = g.px.reduce((s, p) => s + p[0], 0);
    if (share < FAMILY_MIN_SHARE) continue;
    const C = Math.min(weightedQuantile(g.px.map((p) => [p[0], p[2]]), 0.75), FAMILY_MAX_C);
    const vivid = g.px.filter((p) => p[2] >= C * 0.8);
    const src = vivid.length ? vivid : g.px;
    const wSum = src.reduce((s, p) => s + p[0], 0);
    const L = src.reduce((s, p) => s + p[0] * p[1], 0) / wSum;
    const h = circularMean(g.px.map((p) => [p[0] * p[2], p[3]]));
    found.push({ share, L, C, h, rank: share * Math.min(1, C / FULL_C) });
  }
  return found.sort((a, b) => b.rank - a.rank);
}

function analyseImageBitmap(img) {
  const W = 320, H = 180;
  const canvas = document.createElement('canvas');
  canvas.width = W;
  canvas.height = H;
  const ctx = canvas.getContext('2d', { willReadFrequently: true });
  const iw = img.naturalWidth || img.width;
  const ih = img.naturalHeight || img.height;
  const scale = Math.max(W / iw, H / ih);
  const sw = W / scale, sh = H / scale;
  const sx = (iw - sw) * 0.5, sy = (ih - sh) * 0.5;
  ctx.drawImage(img, sx, sy, sw, sh, 0, 0, W, H);
  const data = ctx.getImageData(0, 0, W, H).data;
  const bins = new Map();
  const total = W * H;
  for (let i = 0; i < data.length; i += 4) {
    const r = data[i] & 0xfc;
    const g = data[i + 1] & 0xfc;
    const b = data[i + 2] & 0xfc;
    const key = (r << 16) | (g << 8) | b;
    bins.set(key, (bins.get(key) || 0) + 1);
  }
  const px = [];
  for (const [key, count] of bins.entries()) {
    const r = ((key >> 16) & 0xff) + 2;
    const g = ((key >> 8) & 0xff) + 2;
    const b = (key & 0xff) + 2;
    const [L, C, h] = oklabToLch(rgbToOklab([r, g, b]));
    px.push([count / total, L, C, h]);
  }
  const meanL = px.reduce((s, p) => s + p[0] * p[1], 0);
  const medL = weightedQuantile(px.map((p) => [p[0], p[1]]), 0.5);
  const score = 0.5 * meanL + 0.5 * medL;
  const families = clusterFamilies(px, FAMILY_MIN_C);
  const finalFams = families.length ? families : clusterFamilies(px, TINT_MIN_C);
  return { meanL, medL, score, families: finalFams };
}

// -- Bidirectional Semantic Palette Interpretation ------------------------------------------

function solveStatus(preferred, anchor, accent, grounds, polarity) {
  const [L, C, h] = preferred;
  const acceptable = (hex) => {
    const [, cC, ch] = hexToOklch(hex);
    return (
      grounds.every((g) => contrastRatio(hex, g) >= CONTRAST_TARGET) &&
      deltaE(hex, accent) >= MIN_ACCENT_DISTANCE &&
      cC >= 0.08 &&
      Math.abs(hueOffset(ch, anchor)) <= STATUS_WINDOW - 1
    );
  };
  const first = solveContrast(oklchToHex(L, C, h), grounds, polarity);
  if (acceptable(first)) return first;
  const targetLab = hexToOklab(first);
  let best = first, bestDist = Infinity;
  const lStart = polarity === 'dark' ? 0.56 : 0.34;
  const lEnd = polarity === 'dark' ? 0.90 : 0.62;
  for (let dh = -16; dh <= 16; dh += 4) {
    for (let sL = lStart; sL <= lEnd; sL += 0.03) {
      for (const sC of [C, 0.11, 0.14, 0.17]) {
        const cand = oklchToHex(sL, sC, (anchor + dh + 360) % 360);
        const lab = hexToOklab(cand);
        const d = Math.hypot(lab[0] - targetLab[0], lab[1] - targetLab[1], lab[2] - targetLab[2]);
        if (d < bestDist && acceptable(cand)) {
          bestDist = d;
          best = cand;
        }
      }
    }
  }
  return best;
}

function interpretPalette(analysis, threshold = 0.54, opts = {}) {
  const botanical = opts.botanical !== false;
  const polarity = analysis.score >= threshold ? 'light' : 'dark';
  const fams = analysis.families || [];
  let seed;
  if (fams.length) {
    seed = { ...fams[0] };
    if (seed.share < SEED_MIN_SHARE) seed.C = Math.min(seed.C, SEED_DETAIL_C);
  } else {
    seed = polarity === 'light'
      ? { L: 0.50, C: 0.015, h: 85.0, share: 0 }
      : { L: 0.70, C: 0.0, h: 250.0, share: 0 };
  }
  const { L: sL, C: sC, h: sh } = seed;
  const others = fams.slice(1).filter((f) => f.C >= FAMILY_MIN_C);
  const roles = {};

  // Quiet Botanical: unbleached kozo paper warmth (~18% blend toward warm natural fibre)
  const warmGround = (hex, isDark) => {
    if (!botanical) return hex;
    const warmRef = isDark ? oklchToHex(0.21, 0.010, 68.0) : oklchToHex(0.956, 0.011, 82.0);
    return mixOklab(hex, warmRef, 0.22);
  };

  if (polarity === 'dark') {
    const C0 = Math.min(0.015, sC / 3);
    roles.background = warmGround(oklchToHex(0.19, C0, sh), true);
    roles.background_alt = warmGround(oklchToHex(0.22, C0, sh), true);
    roles.surface = warmGround(oklchToHex(0.255, C0, sh), true);
    roles.surface_alt = warmGround(oklchToHex(0.29, C0, sh), true);
    roles.shadow = oklchToHex(0.05, Math.min(C0, 0.015), botanical ? (sh + hueOffset(sh, 68) * 0.25 + 360) % 360 : sh);
    roles.border = oklchToHex(0.40, Math.min(0.035, Math.max(C0, sC * 0.22)), sh);
  } else {
    const achromatic = sC < 0.015;
    const paperH = achromatic ? 82.0 : sh;
    const C0 = achromatic ? 0.007 : Math.min(0.014, sC / 3.5);
    roles.background = warmGround(oklchToHex(0.955, C0, paperH), false);
    roles.background_alt = warmGround(oklchToHex(0.925, C0 * 1.1, paperH), false);
    roles.surface = warmGround(oklchToHex(0.976, C0 * 0.75, paperH), false);
    roles.surface_alt = warmGround(oklchToHex(0.905, C0 * 1.15, paperH), false);
    roles.shadow = oklchToHex(0.28, Math.min(0.025, Math.max(0.010, C0 * 1.4)), botanical ? (paperH + hueOffset(paperH, 76) * 0.35 + 360) % 360 : paperH);
    roles.border = oklchToHex(0.76, Math.min(0.030, Math.max(C0, sC * 0.22)), paperH);
  }

  const everyGround = [roles.background, roles.background_alt, roles.surface, roles.surface_alt];
  const inkGrounds = [roles.background, roles.background_alt];

  if (polarity === 'dark') {
    roles.foreground = solveContrast(oklchToHex(0.92, Math.min(0.012, sC * 0.1), sh), everyGround, polarity);
    roles.foreground_bright = solveContrast(oklchToHex(0.965, Math.min(0.010, sC * 0.08), sh), inkGrounds, polarity);
    roles.foreground_muted = solveContrast(mixOklab(roles.foreground, roles.background, 0.36), everyGround, polarity);
  } else {
    roles.foreground = solveContrast(oklchToHex(0.23, Math.min(0.016, sC * 0.14), sh), everyGround, polarity);
    roles.foreground_bright = solveContrast(oklchToHex(0.15, Math.min(0.014, sC * 0.12), sh), inkGrounds, polarity);
    roles.foreground_muted = solveContrast(mixOklab(roles.foreground, roles.background, 0.40), everyGround, polarity);
  }

  // Primary & secondary accents (mineral/botanical pigment tempering keeps chroma grounded, never neon)
  const pigmentCap = botanical ? 0.135 : FAMILY_MAX_C;
  const seedTargetL = polarity === 'dark' ? Math.max(sL, 0.68) : Math.min(sL, 0.49);
  const seedAccentC = Math.min(pigmentCap, sC < 0.02 ? (polarity === 'light' ? 0.042 : 0.038) : sC);
  roles.accent = solveContrast(oklchToHex(seedTargetL, seedAccentC, sh), inkGrounds, polarity);
  const [aL, aC, ah] = hexToOklch(roles.accent);

  const second = others.find((f) => Math.abs(hueOffset(f.h, sh)) >= FAMILY_SPAN);
  let accentAltRaw;
  if (second) {
    const s2L = polarity === 'dark' ? Math.max(second.L, 0.68) : Math.min(second.L, 0.49);
    accentAltRaw = oklchToHex(s2L, Math.min(pigmentCap, second.C), second.h);
  } else {
    const toward = others.length ? others[0].h : sh + ANALOGOUS;
    const turn = hueOffset(sh, toward) >= 0 ? ANALOGOUS : -ANALOGOUS;
    accentAltRaw = oklchToHex(
      polarity === 'dark' ? Math.min(0.84, aL + 0.05) : Math.max(0.36, aL - 0.05),
      Math.min(pigmentCap, Math.max(0.04, seedAccentC * 0.8)),
      (sh + turn + 360) % 360
    );
  }
  roles.accent_alt = solveContrast(accentAltRaw, inkGrounds, polarity);

  const rest = others.filter((f) => f !== second);
  const borderRaw = rest.length
    ? oklchToHex(polarity === 'dark' ? rest[0].L : Math.min(rest[0].L, 0.52), rest[0].C, rest[0].h)
    : oklchToHex(polarity === 'dark' ? aL - 0.05 : aL + 0.06, aC * 0.85, ah);
  roles.border_active = solveContrast(borderRaw, inkGrounds, polarity);

  const selBase = rest.length > 1
    ? oklchToHex(polarity === 'dark' ? 0.66 : 0.56, rest[1].C, rest[1].h)
    : oklchToHex(polarity === 'dark' ? 0.66 : 0.56, Math.max(0.045, seedAccentC * 0.65), sh);
  roles.selection = solveContrast(selBase, [roles.background], polarity, MIN_SELECTION_CONTRAST);

  roles.accent_bright = emphasise(roles.accent, inkGrounds, polarity);
  roles.accent_alt_bright = emphasise(roles.accent_alt, inkGrounds, polarity);
  roles.border_active_bright = emphasise(roles.border_active, inkGrounds, polarity);

  // Status roles (hue-anchored, pulled gently toward seed, separated from accent)
  const taken = [sh].concat([second, rest[0]].filter(Boolean).map((f) => f.h));
  for (const [name, anchor] of STATUS_ANCHORS) {
    const near = fams.filter(
      (f) =>
        f.C >= STATUS_MIN_C &&
        taken.every((t) => Math.abs(hueOffset(f.h, t)) > STATUS_TAKEN) &&
        Math.abs(hueOffset(f.h, anchor)) <= STATUS_WINDOW
    );
    let pref;
    if (near.length) {
      const pick = near.reduce((a, b) => (b.share > a.share ? b : a));
      const pL = polarity === 'dark' ? Math.max(pick.L, 0.70) : Math.min(pick.L, 0.50);
      pref = [pL, Math.min(pick.C, STATUS_MAX_C), pick.h];
    } else {
      const pull = sC >= 0.03 ? Math.max(-STATUS_PULL, Math.min(STATUS_PULL, hueOffset(anchor, sh))) : 0;
      const targetL = polarity === 'dark' ? 0.73 : 0.48;
      const targetC = Math.max(0.11, Math.min(0.145, sC || 0.12));
      pref = [targetL, targetC, (anchor + pull + 360) % 360];
    }
    roles[name] = solveStatus(pref, anchor, roles.accent, inkGrounds, polarity);
    roles[`${name}_bright`] = emphasise(roles[name], inkGrounds, polarity);
  }

  // Full On-role guarantees
  roles.on_accent = inkOn(roles.accent);
  roles.on_accent_alt = inkOn(roles.accent_alt);
  roles.on_selection = inkOn(roles.selection);
  roles.on_error = inkOn(roles.error);
  roles.on_warning = inkOn(roles.warning);
  roles.on_success = inkOn(roles.success);
  roles.on_info = inkOn(roles.info);

  // Surface policy defaults
  const surface = polarity === 'dark'
    ? { veilAlpha: 0.80, washiAlpha: 0.90, shadowAlpha: 0.42, scrimAlpha: 0.38, grain: 0.028, blur: 20 }
    : { veilAlpha: 0.87, washiAlpha: 0.93, shadowAlpha: 0.15, scrimAlpha: 0.44, grain: 0.036, blur: 24 };

  // Ink drops for Gallery Ribbon
  const drops = fams.slice(0, 5).map((f) => oklchToHex(
    polarity === 'dark' ? Math.max(0.60, f.L) : Math.min(0.62, Math.max(0.42, f.L)),
    Math.max(0.05, f.C),
    f.h
  ));
  if (drops.length < 3) {
    drops.push(roles.accent, roles.accent_alt, roles.selection);
  }

  return { polarity, brightness: analysis.score, meanL: analysis.meanL, medL: analysis.medL, seed, roles, surface, drops: drops.slice(0, 5), families: fams };
}

function blendPalettes(from, to, t) {
  if (!from || t >= 1) return to;
  if (t <= 0) return from;
  const roles = {};
  for (const k of Object.keys(to.roles)) {
    roles[k] = mixOklab(from.roles[k] || to.roles[k], to.roles[k], t);
  }
  const surface = {};
  for (const k of Object.keys(to.surface)) {
    surface[k] = from.surface[k] + (to.surface[k] - from.surface[k]) * t;
  }
  return {
    ...to,
    roles,
    surface,
    polarity: t < 0.5 ? from.polarity : to.polarity,
  };
}

// -- Built-in Poetic Wallpapers (2 Procedural Light Scenes + 3 Repo CC0 Photos) -------------

function makeSvgDataUrl(svg) {
  return 'data:image/svg+xml;charset=utf-8,' + encodeURIComponent(svg.trim());
}

const SVG_WASHI_MIST = makeSvgDataUrl(`
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 900">
  <defs>
    <linearGradient id="sky" x1="0" y1="0" x2="0.2" y2="1">
      <stop offset="0%" stop-color="#f2ece1"/>
      <stop offset="52%" stop-color="#e7ddd0"/>
      <stop offset="100%" stop-color="#d5cab8"/>
    </linearGradient>
    <radialGradient id="sun" cx="72%" cy="28%" r="42%">
      <stop offset="0%" stop-color="#fbf4e6" stop-opacity="0.95"/>
      <stop offset="45%" stop-color="#ebd5ba" stop-opacity="0.55"/>
      <stop offset="100%" stop-color="#ebd5ba" stop-opacity="0"/>
    </radialGradient>
    <linearGradient id="m1" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#c3c8be" stop-opacity="0.85"/>
      <stop offset="100%" stop-color="#dfe2da" stop-opacity="0.2"/>
    </linearGradient>
    <linearGradient id="m2" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#9ca694" stop-opacity="0.82"/>
      <stop offset="100%" stop-color="#d6d5c8" stop-opacity="0.15"/>
    </linearGradient>
    <linearGradient id="m3" x1="0" y1="0" x2="0" y2="1">
      <stop offset="0%" stop-color="#b88469" stop-opacity="0.62"/>
      <stop offset="100%" stop-color="#e3d5c5" stop-opacity="0.1"/>
    </linearGradient>
    <filter id="soft"><feGaussianBlur stdDeviation="16"/></filter>
  </defs>
  <rect width="1600" height="900" fill="url(#sky)"/>
  <rect width="1600" height="900" fill="url(#sun)"/>
  <circle cx="1152" cy="252" r="92" fill="#fcf7ee" opacity="0.85" filter="url(#soft)"/>
  <path d="M0,560 Q320,410 680,490 T1600,440 L1600,900 L0,900 Z" fill="url(#m1)" filter="url(#soft)"/>
  <path d="M0,650 Q420,510 880,610 T1600,560 L1600,900 L0,900 Z" fill="url(#m2)"/>
  <path d="M0,745 Q520,640 1050,730 T1600,695 L1600,900 L0,900 Z" fill="url(#m3)"/>
  <path d="M0,810 Q600,760 1200,820 T1600,795 L1600,900 L0,900 Z" fill="#efe9df" opacity="0.65" filter="url(#soft)"/>
</svg>`);

const SVG_SAKURA_INK = makeSvgDataUrl(`
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1600 900">
  <defs>
    <linearGradient id="bg" x1="0" y1="0" x2="1" y2="1">
      <stop offset="0%" stop-color="#f6eeec"/>
      <stop offset="48%" stop-color="#ecdee0"/>
      <stop offset="100%" stop-color="#ded2d8"/>
    </linearGradient>
    <radialGradient id="blush" cx="28%" cy="32%" r="48%">
      <stop offset="0%" stop-color="#e8b8b6" stop-opacity="0.62"/>
      <stop offset="60%" stop-color="#e3c6c9" stop-opacity="0.22"/>
      <stop offset="100%" stop-color="#e3c6c9" stop-opacity="0"/>
    </radialGradient>
    <radialGradient id="mist" cx="76%" cy="68%" r="46%">
      <stop offset="0%" stop-color="#b9c3d4" stop-opacity="0.48"/>
      <stop offset="100%" stop-color="#b9c3d4" stop-opacity="0"/>
    </radialGradient>
    <filter id="b2"><feGaussianBlur stdDeviation="24"/></filter>
  </defs>
  <rect width="1600" height="900" fill="url(#bg)"/>
  <rect width="1600" height="900" fill="url(#blush)"/>
  <rect width="1600" height="900" fill="url(#mist)"/>
  <ellipse cx="420" cy="310" rx="280" ry="150" fill="#d99a9c" opacity="0.28" filter="url(#b2)"/>
  <ellipse cx="1160" cy="610" rx="340" ry="170" fill="#8b9ab2" opacity="0.24" filter="url(#b2)"/>
  <path d="M-40,700 Q460,560 940,660 T1640,590 L1640,940 L-40,940 Z" fill="#cabac4" opacity="0.42" filter="url(#b2)"/>
  <path d="M-40,790 Q520,700 1060,780 T1640,740 L1640,940 L-40,940 Z" fill="#f7f1ef" opacity="0.72" filter="url(#b2)"/>
</svg>`);

const BUILTIN_WALLPAPERS = [
  {
    id: 'washi-morning-mist',
    name: 'Morning Washi Mist',
    subtitle: 'Daylight paper & sage mist · Light showcase',
    src: SVG_WASHI_MIST,
    analysis: {
      meanL: 0.802,
      medL: 0.824,
      score: 0.813,
      families: [
        { share: 0.34, L: 0.62, C: 0.068, h: 122.0, rank: 0.145 },
        { share: 0.24, L: 0.64, C: 0.088, h: 44.0, rank: 0.132 },
        { share: 0.18, L: 0.72, C: 0.055, h: 78.0, rank: 0.062 },
      ],
    },
  },
  {
    id: 'sakura-limestone',
    name: 'Sakura & Limestone',
    subtitle: 'Soft dawn blush & slate · Light showcase',
    src: SVG_SAKURA_INK,
    analysis: {
      meanL: 0.794,
      medL: 0.812,
      score: 0.803,
      families: [
        { share: 0.36, L: 0.66, C: 0.082, h: 14.0, rank: 0.184 },
        { share: 0.22, L: 0.62, C: 0.064, h: 254.0, rank: 0.088 },
        { share: 0.14, L: 0.71, C: 0.054, h: 342.0, rank: 0.047 },
      ],
    },
  },
  {
    id: 'wilderness-valley',
    name: 'Wilderness Valley',
    subtitle: 'Golden misty forest · Borderline threshold test (0.476)',
    src: '../../theme/Pictures/Wallpapers/wilderness-valley.jpg',
    analysis: {
      meanL: 0.468,
      medL: 0.484,
      score: 0.476,
      families: [
        { share: 0.321, L: 0.568, C: 0.053, h: 101.5, rank: 0.106 },
        { share: 0.09, L: 0.59, C: 0.046, h: 74.0, rank: 0.026 },
      ],
    },
  },
  {
    id: 'lofoten-aurora',
    name: 'Lofoten Aurora',
    subtitle: 'Northern lights & fjord night · Dark showcase',
    src: '../../theme/Pictures/Wallpapers/lofoten-aurora.jpg',
    analysis: {
      meanL: 0.406,
      medL: 0.351,
      score: 0.379,
      families: [
        { share: 0.314, L: 0.610, C: 0.124, h: 139.0, rank: 0.243 },
        { share: 0.062, L: 0.359, C: 0.057, h: 165.0, rank: 0.022 },
        { share: 0.040, L: 0.267, C: 0.048, h: 246.0, rank: 0.012 },
        { share: 0.011, L: 0.475, C: 0.064, h: 332.4, rank: 0.0044 },
      ],
    },
  },
  {
    id: 'budapest-bridge',
    name: 'Budapest Bridge',
    subtitle: 'Warm amber night city · Dark showcase',
    src: '../../theme/Pictures/Wallpapers/budapest-chain-bridge-night.jpg',
    analysis: {
      meanL: 0.332,
      medL: 0.283,
      score: 0.307,
      families: [
        { share: 0.545, L: 0.487, C: 0.083, h: 72.0, rank: 0.283 },
        { share: 0.008, L: 0.468, C: 0.059, h: 103.4, rank: 0.003 },
        { share: 0.006, L: 0.299, C: 0.055, h: 34.0, rank: 0.002 },
      ],
    },
  },
];

  global.WashiOKLCH = {
    hexToRgb,
    rgbToHex,
    hexToRgbStr,
    hexToOklab,
    hexToOklch,
    oklchToHex,
    mixOklab,
    deltaE,
    luminance,
    contrastRatio,
    analyseImageBitmap,
    interpretPalette,
    blendPalettes,
    BUILTIN_WALLPAPERS,
  };
})(window);
