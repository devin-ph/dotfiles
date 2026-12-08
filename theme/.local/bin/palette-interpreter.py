#!/usr/bin/env python3
"""Palette interpreter v4: wallpaper -> bidirectional semantic palette (ADR-0001, ADR-0012, ADR-0013).

    palette-interpreter.py <wallpaper> <semantic.env>

The wallpaper is read as the screen shows it (cropped to 16:9 to cover, as awww does) in OKLCH:
  - Polarity is determined solely by perceptual brightness:
      brightness = 0.5 * mean(L) + 0.5 * median(L)
      polarity   = "light" if brightness >= 0.54 else "dark"
  - Pixels with chroma >= FAMILY_MIN_C are grouped into hue families within FAMILY_SPAN and ranked
    by area x min(1, C / 0.16) (ADR-0012).
  - Unbleached Kozo paper warmth blends every ground ~22% in OKLab toward a subtle warm natural-fibre
    anchor (Light: L=0.956, C=0.011, h=82°; Dark: L=0.21, C=0.010, h=68°). Achromatic light seeds
    receive a delicate warm paper tint (h=85°, C=0.005).
  - Mineral pigment tempering caps accent chroma at C <= 0.135 while preserving hue.
  - Bidirectional contrast solving lifts ink in Dark polarity and darkens ink in Light polarity,
    with full on_* guarantees on every coloured fill and a polarity-aware ANSI 16-colour ramp.
  - Fixed-dark Tier C tokens (dark_*) are always emitted from the same hue families so dark-only
    consumers (Spotify, Discord) stay readable while staying harmonised with any Light wallpaper.

Output is metadata (polarity, wallpaper_brightness, swatches) plus every role as ROLE="#rrggbb"
with ROLE_rgb, ROLE_strip and ROLE_hsl forms. All guarantees are verified before writing; any
violation exits 2 rather than shipping an unreadable palette.
"""
import colorsys
import math
import sys

from PIL import Image, ImageOps, UnidentifiedImageError

POLARITY_THRESHOLD = 0.54
MIN_CONTRAST = 4.5
MIN_SELECTION_CONTRAST = 3.0
MIN_ACCENT_DISTANCE = 0.08
# Margins so guarantees survive 8-bit sRGB channel rounding.
CONTRAST_TARGET = MIN_CONTRAST + 0.06
SELECTION_CONTRAST_TARGET = MIN_SELECTION_CONTRAST + 0.05
DISTANCE_TARGET = MIN_ACCENT_DISTANCE + 0.005

# Quiet Botanical Kozo paper warmth & mineral pigment tempering (DESIGN.md §2.2).
KOZO_ANCHOR = {
    'dark': (0.21, 0.010, 68.0),
    'light': (0.956, 0.011, 82.0),
}
KOZO_BLEND = 0.22
PIGMENT_MAX_C = 0.135
BACKGROUND_L = {
    'dark': (0.16, 0.24),
    'light': (0.92, 0.98),
}

CHROMATIC_C = 0.03          # a seed at least this chromatic tints status hues
STATUS_ANCHORS = (('error', 25.0), ('warning', 80.0), ('success', 145.0), ('info', 235.0))
STATUS_WINDOW = 20.0
STATUS_PULL = 12.0
STATUS_MIN_C = 0.10         # a family needs this much chroma to read as its state
STATUS_L = {'dark': 0.73, 'light': 0.48}
STATUS_C = {'dark': (0.11, 0.14), 'light': (0.10, 0.15)}
STATUS_MAX_C = 0.17
STATUS_TAKEN = 8.0          # degrees: a family this near an accent's hue is that accent
BRIGHT_STEP = 0.07
EXTRACTED = 6

# Reading the wallpaper.
SAMPLE = (320, 180)         # 16:9, cropped to cover, as awww shows the wallpaper
FAMILY_MIN_C = 0.04         # a pixel with less chroma belongs to no family
TINT_MIN_C = 0.015          # ...unless the image has no family: then its tint is the seed
FAMILY_SPAN = 25.0          # degrees: pixels within this of a family's hue join it
FAMILY_MIN_SHARE = 0.005    # a family smaller than 0.5% of the image is dropped
FAMILY_C_QUANTILE = 0.75    # a family's chroma: its vivid pixels', not its average
FAMILY_MAX_C = 0.20
FULL_C = 0.16               # rank = share x min(1, C / FULL_C)
SEED_MIN_SHARE = 0.02       # a seed covering less is a detail: its chroma is capped at SEED_DETAIL_C
SEED_DETAIL_C = 0.05
ANALOGOUS = 30.0            # degrees: accent_alt's hue offset when the image has no second family

ON_PAIRS = (
    ('on_accent', 'accent'),
    ('on_accent_alt', 'accent_alt'),
    ('on_selection', 'selection'),
    ('on_error', 'error'),
    ('on_warning', 'warning'),
    ('on_success', 'success'),
    ('on_info', 'info'),
)

DARK_ROLES = (
    'background', 'background_alt', 'surface', 'surface_alt',
    'foreground', 'foreground_bright', 'foreground_muted',
    'accent', 'accent_alt', 'accent_bright', 'accent_alt_bright',
    'selection', 'border', 'border_active', 'border_active_bright', 'shadow',
    'on_accent', 'on_accent_alt', 'on_selection',
    'error', 'error_bright', 'warning', 'warning_bright',
    'success', 'success_bright', 'info', 'info_bright',
    'on_error', 'on_warning', 'on_success', 'on_info',
)

ORDER = (
    'background', 'background_alt', 'surface', 'surface_alt',
    'foreground', 'foreground_muted', 'foreground_bright',
    'accent', 'accent_bright', 'accent_alt', 'accent_alt_bright',
    'border', 'border_active', 'border_active_bright', 'selection',
    'success', 'success_bright', 'warning', 'warning_bright',
    'error', 'error_bright', 'info', 'info_bright',
    'on_accent', 'on_accent_alt', 'on_selection',
    'on_error', 'on_warning', 'on_success', 'on_info',
    'shadow',
    *(f'extracted_{i + 1}' for i in range(EXTRACTED)),
    *(f'color{i}' for i in range(16)),
)


# -- colour spaces --------------------------------------------------------------------------

def hex_rgb(value):
    value = value.strip().lstrip('#')
    if len(value) != 6:
        raise ValueError(f'not a #rrggbb colour: {value!r}')
    return tuple(int(value[i:i + 2], 16) for i in (0, 2, 4))


def rgb_hex(rgb):
    return '#' + ''.join(f'{max(0, min(255, round(c))):02x}' for c in rgb)


def to_linear(c):
    c /= 255
    return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4


def from_linear(c):
    c = 12.92 * c if c <= 0.0031308 else 1.055 * c ** (1 / 2.4) - 0.055
    return c * 255


def lab_rgb(rgb):
    r, g, b = (to_linear(c) for c in rgb)
    l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b
    m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b
    s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b
    l, m, s = (math.copysign(abs(x) ** (1 / 3), x) for x in (l, m, s))
    return (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
            1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
            0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)


def lab_of(value):
    return lab_rgb(hex_rgb(value))


def lab_linear(L, a, b):
    l = (L + 0.3963377774 * a + 0.2158037573 * b) ** 3
    m = (L - 0.1055613458 * a - 0.0638541728 * b) ** 3
    s = (L - 0.0894841775 * a - 1.2914855480 * b) ** 3
    return (4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
            -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
            -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)


def lch_lab(L, a, b):
    return L, math.hypot(a, b), math.degrees(math.atan2(b, a)) % 360


def lch_of(value):
    return lch_lab(*lab_of(value))


def lch(L, C, h):
    """#rrggbb for OKLCH (L, C, h), reducing chroma at fixed L and h until it is in sRGB."""
    L = max(0.0, min(1.0, L))
    C = max(0.0, C)
    rad = math.radians(h)
    cos_h, sin_h = math.cos(rad), math.sin(rad)

    def linear(chroma):
        return lab_linear(L, chroma * cos_h, chroma * sin_h)

    def inside(rgb):
        return all(-1e-6 <= c <= 1 + 1e-6 for c in rgb)

    if not inside(linear(C)):
        low, high = 0.0, C
        for _ in range(30):
            middle = (low + high) / 2
            low, high = (middle, high) if inside(linear(middle)) else (low, middle)
        C = low
    return rgb_hex(from_linear(max(0.0, min(1.0, c))) for c in linear(C))


def mix(a, b, weight):
    """OKLab mix: weight 0 is all a, 1 is all b."""
    la, lb = lab_of(a), lab_of(b)
    L, A, B = (x + (y - x) * weight for x, y in zip(la, lb))
    return lch(L, math.hypot(A, B), math.degrees(math.atan2(B, A)) % 360)


def delta_e(a, b):
    return math.dist(lab_of(a), lab_of(b))


def hue_offset(h, toward):
    """Signed shortest rotation from h to toward, in degrees."""
    return (toward - h + 180) % 360 - 180


def luminance(value):
    r, g, b = (to_linear(c) for c in hex_rgb(value))
    return 0.2126 * r + 0.7152 * g + 0.0722 * b


def contrast(a, b):
    high, low = sorted((luminance(a), luminance(b)), reverse=True)
    return (high + 0.05) / (low + 0.05)


# -- bidirectional contrast & pigment helpers -----------------------------------------------

def solve_contrast(value, grounds, polarity, target=CONTRAST_TARGET):
    """Adjust OKLCH lightness (lifted in Dark, darkened in Light; hue and sRGB-feasible chroma
    preserved) until value reaches target contrast on every ground."""
    if all(contrast(value, g) >= target for g in grounds):
        return value
    L, C, h = lch_of(value)
    if polarity == 'dark':
        low, high = L, 1.0
        for _ in range(30):
            middle = (low + high) / 2
            if all(contrast(lch(middle, C, h), g) >= target for g in grounds):
                high = middle
            else:
                low = middle
        found = lch(high, C, h)
        if all(contrast(found, g) >= target for g in grounds):
            return found
        return '#f5f4f0' if all(contrast('#f5f4f0', g) >= target for g in grounds) else '#ffffff'
    low, high = 0.0, L
    for _ in range(30):
        middle = (low + high) / 2
        if all(contrast(lch(middle, C, h), g) >= target for g in grounds):
            low = middle
        else:
            high = middle
    found = lch(low, C, h)
    if all(contrast(found, g) >= target for g in grounds):
        return found
    return '#1a1917' if all(contrast('#1a1917', g) >= target for g in grounds) else '#000000'


def temper_accent(L, C, h, grounds, polarity, cap=PIGMENT_MAX_C):
    """Temper chroma to the mineral pigment ceiling and solve contrast on grounds, ensuring
    8-bit sRGB rounding never pushes chroma above cap."""
    chroma = min(max(0.0, C), cap - 0.001)
    colour = solve_contrast(lch(L, chroma, h), grounds, polarity)
    while lch_of(colour)[1] > cap and chroma > 0.002:
        chroma = max(0.0, chroma - 0.002)
        colour = solve_contrast(lch(L, chroma, h), grounds, polarity)
    return colour


def ink_on(ground):
    """Text colour for content drawn on ground: a tinted ink of the ground's hue when it reads,
    otherwise neutral black or white (mathematically guaranteed >= 4.58:1 on any colour)."""
    _, C, h = lch_of(ground)
    dark = [lch(L, min(C, 0.025), h) for L in (0.20, 0.14, 0.08)] + ['#000000']
    light = [lch(L, min(C, 0.015), h) for L in (0.96, 0.98)] + ['#ffffff']
    prefer_dark = contrast('#000000', ground) >= contrast('#ffffff', ground)
    for candidate in (dark + light) if prefer_dark else (light + dark):
        if contrast(candidate, ground) >= CONTRAST_TARGET:
            return candidate
    return '#000000' if prefer_dark else '#ffffff'


def emphasise(value, grounds, polarity, cap=None):
    """Shift value toward higher contrast: lighter in Dark (<= 0.94), darker in Light (>= 0.22)."""
    L, C, h = lch_of(value)
    next_l = min(L + BRIGHT_STEP, 0.94) if polarity == 'dark' else max(L - BRIGHT_STEP, 0.22)
    if cap is not None:
        return temper_accent(next_l, min(C, cap), h, grounds, polarity, cap=cap)
    return solve_contrast(lch(next_l, C, h), grounds, polarity)


def warm_ground(value, polarity):
    """Blend a ground ~22% in OKLab toward the unbleached Kozo paper natural-fibre anchor."""
    return mix(value, lch(*KOZO_ANCHOR[polarity]), KOZO_BLEND)


# -- reading the wallpaper ------------------------------------------------------------------

def pixels_from_image(image):
    """[(share, L, C, h)] from a PIL image, cropped to 16:9 SAMPLE if needed, 6-bit quantised."""
    if image.mode != 'RGB':
        image = image.convert('RGB')
    if image.size != SAMPLE:
        image = ImageOps.fit(image, SAMPLE, Image.Resampling.LANCZOS)
    counts = image.point(lambda v: v & 0xFC).getcolors(SAMPLE[0] * SAMPLE[1])
    total = SAMPLE[0] * SAMPLE[1]
    return [(n / total, *lch_lab(*lab_rgb((r + 2, g + 2, b + 2)))) for n, (r, g, b) in counts]


def pixels(path):
    """[(share, L, C, h)] of the wallpaper as shown, its channels quantised to 6 bits."""
    try:
        with Image.open(path) as image:
            image.draft('RGB', (SAMPLE[0] * 2, SAMPLE[1] * 2))  # JPEG: decode at a reduced scale
            image = ImageOps.exif_transpose(image).convert('RGB')
            # Other formats decode whole: a box reduction first makes resampling ~10x cheaper.
            image = image.reduce(max(1, min(image.width // (SAMPLE[0] * 2), image.height // (SAMPLE[1] * 2))))
            image = ImageOps.fit(image, SAMPLE, Image.Resampling.LANCZOS)
            return pixels_from_image(image)
    except (UnidentifiedImageError, Image.DecompressionBombError) as error:
        raise ValueError(f'cannot read {path}: {error}') from None


def circular_mean(pairs):
    x = sum(w * math.cos(math.radians(h)) for w, h in pairs)
    y = sum(w * math.sin(math.radians(h)) for w, h in pairs)
    return math.degrees(math.atan2(y, x)) % 360


def weighted_quantile(pairs, q):
    pairs = sorted(pairs, key=lambda p: p[1])
    total, run = sum(w for w, _ in pairs), 0.0
    for w, value in pairs:
        run += w
        if run >= q * total:
            return value
    return pairs[-1][1]


def families(px, min_c=FAMILY_MIN_C):
    """Hue families ranked by area x chroma: [{share, L, C, h, rank}]. Pixels join the first family
    (largest first) within FAMILY_SPAN; families are then recentred and merged three times."""
    groups = []
    for p in sorted((p for p in px if p[2] >= min_c), key=lambda p: -p[0]):
        for group in groups:
            if abs(hue_offset(p[3], group['h'])) <= FAMILY_SPAN:
                group['px'].append(p)
                break
        else:
            groups.append({'h': p[3], 'px': [p]})
    for _ in range(3):
        for group in groups:
            group['h'] = circular_mean([(p[0] * p[2], p[3]) for p in group['px']])
        merged = []
        for group in sorted(groups, key=lambda g: -sum(p[0] for p in g['px'])):
            for other in merged:
                if abs(hue_offset(group['h'], other['h'])) <= FAMILY_SPAN:
                    other['px'] += group['px']
                    break
            else:
                merged.append(group)
        groups = merged
    found = []
    for group in groups:
        share = sum(p[0] for p in group['px'])
        if share < FAMILY_MIN_SHARE:
            continue
        C = min(weighted_quantile([(p[0], p[2]) for p in group['px']], FAMILY_C_QUANTILE), FAMILY_MAX_C)
        vivid = [p for p in group['px'] if p[2] >= C * 0.8] or group['px']
        L = sum(p[0] * p[1] for p in vivid) / sum(p[0] for p in vivid)
        h = circular_mean([(p[0] * p[2], p[3]) for p in group['px']])
        found.append({'share': share, 'L': L, 'C': C, 'h': h, 'rank': share * min(1.0, C / FULL_C)})
    return sorted(found, key=lambda f: -f['rank'])


def analyse_pixels(px):
    """Compute perceptual brightness, polarity and ranked hue families from sampled pixels."""
    mean_l = sum(p[0] * p[1] for p in px)
    med_l = weighted_quantile([(p[0], p[1]) for p in px], 0.5)
    brightness = 0.5 * mean_l + 0.5 * med_l
    polarity = 'light' if brightness >= POLARITY_THRESHOLD else 'dark'
    fams = families(px) or families(px, TINT_MIN_C)
    return {
        'mean_l': mean_l,
        'med_l': med_l,
        'brightness': brightness,
        'polarity': polarity,
        'families': fams,
    }


def analyse_wallpaper(path):
    """Read a wallpaper file and return its OKLCH analysis dict."""
    return analyse_pixels(pixels(path))


def wallpaper_families(path):
    """Backward-compatible helper returning only the ranked hue families."""
    return analyse_wallpaper(path)['families']


def extract_swatches(fams, roles, polarity):
    """Return 4-5 organic hue-family ink-drop hex swatches for the wallpaper picker ribbon."""
    drops = []
    for fam in fams[:5]:
        L = max(0.60, fam['L']) if polarity == 'dark' else min(0.62, max(0.42, fam['L']))
        C = min(PIGMENT_MAX_C, max(0.05, fam['C']))
        swatch = lch(L, C, fam['h'])
        if swatch not in drops:
            drops.append(swatch)
    fallbacks = (
        roles['accent'], roles['accent_alt'], roles['selection'],
        roles['border_active'], roles['foreground_muted'],
    )
    for colour in fallbacks:
        if len(drops) >= 4:
            break
        if colour not in drops:
            drops.append(colour)
    return drops[:5]


def thumbnail_metadata(image):
    """Fast metadata for wallpaper-library's thumbnail index: polarity, brightness and swatches."""
    analysis = analyse_pixels(pixels_from_image(image))
    roles, _ = build_ramp(analysis['families'], analysis['polarity'])
    return {
        'polarity': analysis['polarity'],
        'brightness': round(analysis['brightness'], 4),
        'swatches': extract_swatches(analysis['families'], roles, analysis['polarity']),
    }


# -- interpretation -------------------------------------------------------------------------

def status_colour(preferred, anchor, accent, grounds, polarity):
    """The colour nearest preferred (OKLab) that reads on grounds, keeps its hue within the
    anchor's window and its chroma visible, and stands ΔE >= 0.08 away from the accent."""
    L, C, h = preferred

    def acceptable(colour, min_chroma=0.085):
        _, cC, ch = lch_of(colour)
        return (all(contrast(colour, g) >= CONTRAST_TARGET for g in grounds)
                and delta_e(colour, accent) >= DISTANCE_TARGET
                and cC >= min_chroma
                and abs(hue_offset(ch, anchor)) <= STATUS_WINDOW - 1)

    first = solve_contrast(lch(L, C, h), grounds, polarity)
    if acceptable(first):
        return first
    target = lab_of(first)
    l_values = ([0.55 + step * 0.01 for step in range(41)]
                if polarity == 'dark' else
                [0.32 + step * 0.01 for step in range(29)])
    for min_chroma in (0.085, 0.08):
        best, best_distance = None, math.inf
        for dh in range(-int(STATUS_WINDOW) + 2, int(STATUS_WINDOW) - 1, 2):
            for sL in l_values:
                for chroma in (C, 0.10, 0.13, 0.16):
                    colour = lch(sL, chroma, (anchor + dh) % 360)
                    distance = math.dist(lab_of(colour), target)
                    if distance < best_distance and acceptable(colour, min_chroma=min_chroma):
                        best, best_distance = colour, distance
        if best is not None:
            return best
    raise RuntimeError(f'no {polarity} status colour near {anchor}° fits the guarantees')


def build_ramp(fams, polarity):
    """Build a complete semantic tonal ramp for one polarity ('dark' or 'light')."""
    roles, notes = {}, {}
    if fams:
        seed = dict(fams[0])
        if seed['share'] < SEED_MIN_SHARE:
            seed['C'] = min(seed['C'], SEED_DETAIL_C)
    else:
        seed = ({'L': 0.50, 'C': 0.0, 'h': 85.0, 'share': 0.0}
                if polarity == 'light' else
                {'L': 0.70, 'C': 0.0, 'h': 250.0, 'share': 0.0})
    sL, sC, sh = seed['L'], seed['C'], seed['h']
    others = [f for f in fams[1:] if f['C'] >= FAMILY_MIN_C]

    # Grounds, shadow and border with Kozo paper warmth (DESIGN.md §2.2).
    if polarity == 'dark':
        paper_h = sh
        C0 = min(0.015, sC / 3.0)
        roles['background'] = warm_ground(lch(0.19, C0, paper_h), 'dark')
        roles['background_alt'] = warm_ground(lch(0.22, C0, paper_h), 'dark')
        roles['surface'] = warm_ground(lch(0.255, C0, paper_h), 'dark')
        roles['surface_alt'] = warm_ground(lch(0.29, C0, paper_h), 'dark')
        roles['shadow'] = lch(0.05, min(C0, 0.015), (paper_h + hue_offset(paper_h, 68.0) * 0.25) % 360)
        roles['border'] = lch(0.40, min(0.035, max(C0, sC * 0.22)), paper_h)
    else:
        achromatic = sC < 0.015
        paper_h = 85.0 if achromatic else sh
        C0 = 0.005 if achromatic else min(0.014, sC / 3.5)
        roles['background'] = warm_ground(lch(0.955, C0, paper_h), 'light')
        roles['background_alt'] = warm_ground(lch(0.925, min(0.014, C0 * 1.1), paper_h), 'light')
        roles['surface'] = warm_ground(lch(0.975, C0 * 0.75, paper_h), 'light')
        roles['surface_alt'] = warm_ground(lch(0.905, min(0.014, C0 * 1.15), paper_h), 'light')
        roles['shadow'] = lch(0.28, min(0.025, max(0.010, C0 * 1.4)),
                              (paper_h + hue_offset(paper_h, 76.0) * 0.35) % 360)
        roles['border'] = lch(0.76, min(0.030, max(C0, sC * 0.22)), paper_h)

    bg = roles['background']
    every_ground = [roles['background'], roles['background_alt'], roles['surface'], roles['surface_alt']]
    ink_grounds = [bg, roles['background_alt']]

    # Foreground ink hierarchy (every foreground role >= 4.5:1 on every ground).
    if polarity == 'dark':
        roles['foreground'] = solve_contrast(lch(0.92, min(0.012, sC * 0.1), paper_h), every_ground, 'dark')
        roles['foreground_bright'] = solve_contrast(lch(0.965, min(0.010, sC * 0.08), paper_h), every_ground, 'dark')
        roles['foreground_muted'] = solve_contrast(mix(roles['foreground'], bg, 0.36), every_ground, 'dark')
    else:
        roles['foreground'] = solve_contrast(lch(0.23, min(0.016, sC * 0.14), paper_h), every_ground, 'light')
        roles['foreground_bright'] = solve_contrast(lch(0.15, min(0.014, sC * 0.12), paper_h), every_ground, 'light')
        roles['foreground_muted'] = solve_contrast(mix(roles['foreground'], bg, 0.40), every_ground, 'light')

    # Primary and secondary accents with mineral pigment tempering (C <= 0.135).
    accent_h = paper_h if (polarity == 'light' and sC < 0.015) else sh
    seed_accent_c = min(PIGMENT_MAX_C, (0.042 if polarity == 'light' else 0.038) if sC < 0.02 else sC)
    seed_target_l = min(max(sL, 0.68), 0.85) if polarity == 'dark' else max(min(sL, 0.49), 0.34)
    roles['accent'] = temper_accent(seed_target_l, seed_accent_c, accent_h, ink_grounds, polarity)
    aL, aC, ah = lch_of(roles['accent'])

    second = next((f for f in others if abs(hue_offset(f['h'], sh)) >= FAMILY_SPAN), None)
    if second:
        s2L = min(max(second['L'], 0.68), 0.85) if polarity == 'dark' else max(min(second['L'], 0.49), 0.34)
        roles['accent_alt'] = temper_accent(s2L, second['C'], second['h'], ink_grounds, polarity)
    else:
        toward = others[0]['h'] if others else ah + ANALOGOUS
        turn = ANALOGOUS if hue_offset(ah, toward) >= 0 else -ANALOGOUS
        alt_l = min(0.84, aL + 0.05) if polarity == 'dark' else max(0.34, aL - 0.05)
        roles['accent_alt'] = temper_accent(alt_l, max(0.04, seed_accent_c * 0.8), (ah + turn) % 360,
                                            ink_grounds, polarity)

    rest = [f for f in others if f is not second]
    if rest:
        bL = min(max(rest[0]['L'], 0.65), 0.85) if polarity == 'dark' else max(min(rest[0]['L'], 0.52), 0.34)
        roles['border_active'] = temper_accent(bL, rest[0]['C'], rest[0]['h'], ink_grounds, polarity)
    else:
        roles['border_active'] = temper_accent(aL - 0.05 if polarity == 'dark' else aL + 0.06,
                                               aC * 0.85, ah, ink_grounds, polarity)

    sel_l = 0.66 if polarity == 'dark' else 0.56
    if len(rest) > 1:
        sel_raw = lch(sel_l, min(PIGMENT_MAX_C, rest[1]['C']), rest[1]['h'])
    else:
        sel_raw = lch(sel_l, max(0.045, seed_accent_c * 0.65), ah)
    roles['selection'] = solve_contrast(sel_raw, [bg], polarity, SELECTION_CONTRAST_TARGET)

    for name in ('accent', 'accent_alt', 'border_active'):
        roles[name + '_bright'] = emphasise(roles[name], ink_grounds, polarity, cap=PIGMENT_MAX_C)

    # Extracted: top hue families readable in the current polarity.
    pool = [f for f in fams if f['C'] >= FAMILY_MIN_C][:EXTRACTED]
    if pool:
        extracted = [
            temper_accent(
                min(max(f['L'], 0.66), 0.86) if polarity == 'dark' else max(min(f['L'], 0.50), 0.32),
                f['C'], f['h'], ink_grounds, polarity,
            )
            for f in pool
        ]
    else:
        base_l = 0.76 if polarity == 'dark' else 0.45
        extracted = [
            temper_accent(base_l, max(0.035, seed_accent_c * 0.8), (ah + d) % 360, ink_grounds, polarity)
            for d in (0, 40, -40, 20, -20)
        ] + [roles['accent_alt']]
    for index in range(EXTRACTED):
        roles[f'extracted_{index + 1}'] = extracted[index % len(extracted)]

    # Status roles: hue-anchored, pulled gently toward seed, separated from accent.
    taken = [sh] + [f['h'] for f in (second, rest[0] if rest else None) if f]
    c_lo, c_hi = STATUS_C[polarity]
    for name, anchor in STATUS_ANCHORS:
        near = [f for f in fams if f['C'] >= STATUS_MIN_C
                and all(abs(hue_offset(f['h'], t)) > STATUS_TAKEN for t in taken)
                and abs(hue_offset(f['h'], anchor)) <= STATUS_WINDOW]
        if near:
            pick = max(near, key=lambda f: f['share'])
            pL = max(pick['L'], 0.70) if polarity == 'dark' else min(pick['L'], 0.50)
            preferred = (pL, min(pick['C'], STATUS_MAX_C), pick['h'])
            notes[name] = 'family'
        else:
            pull = max(-STATUS_PULL, min(STATUS_PULL, hue_offset(anchor, sh))) if sC >= CHROMATIC_C else 0.0
            preferred = (STATUS_L[polarity], max(c_lo, min(c_hi, sC or 0.12)), (anchor + pull) % 360)
            notes[name] = 'synth'
        roles[name] = status_colour(preferred, anchor, roles['accent'], ink_grounds, polarity)
        roles[name + '_bright'] = emphasise(roles[name], ink_grounds, polarity)

    # Full on_* role set: >= 4.5:1 on every coloured fill.
    for on_name, fill_name in ON_PAIRS:
        roles[on_name] = ink_on(roles[fill_name])

    # Polarity-aware ANSI 16-colour terminal palette.
    # In Light mode, CLI tools (bat, eza, yay, pacman, git, TUIs) frequently emit ANSI white
    # (color7) and bright white (color15) as regular/bold text; keeping them as dark ink
    # (matching Catppuccin Latte / Rose Pine Dawn) guarantees >= 4.5:1 legibility on light paper.
    if polarity == 'dark':
        roles['color0'] = roles['background_alt']
        roles['color7'] = roles['foreground']
        roles['color15'] = roles['foreground_bright']
    else:
        roles['color0'] = roles['foreground']
        roles['color7'] = solve_contrast(mix(roles['foreground'], bg, 0.22), every_ground, 'light')
        roles['color15'] = roles['foreground_bright']
    roles['color8'] = roles['foreground_muted']
    roles['color1'] = roles['error']
    roles['color9'] = roles['error_bright']
    roles['color2'] = roles['success']
    roles['color10'] = roles['success_bright']
    roles['color3'] = roles['warning']
    roles['color11'] = roles['warning_bright']
    roles['color4'] = roles['accent']
    roles['color12'] = roles['accent_bright']
    roles['color5'] = roles['accent_alt']
    roles['color13'] = roles['accent_alt_bright']
    roles['color6'] = roles['border_active']
    roles['color14'] = roles['border_active_bright']

    notes['families'] = len(fams)
    notes['seed'] = (sh, sC, fams[0]['share'] if fams else 0.0)
    return roles, notes


def interpret(analysis):
    """Interpret a wallpaper analysis (or legacy list of families) into roles, dark_roles and notes."""
    if isinstance(analysis, list):
        fams = analysis
        polarity = 'dark'
        brightness, mean_l, med_l = 0.35, 0.35, 0.35
    else:
        fams = analysis['families']
        polarity = analysis['polarity']
        brightness = analysis['brightness']
        mean_l = analysis['mean_l']
        med_l = analysis['med_l']

    roles, notes = build_ramp(fams, polarity)
    if polarity == 'dark':
        dark_roles = roles
    else:
        dark_roles, _ = build_ramp(fams, 'dark')

    swatches = extract_swatches(fams, roles, polarity)
    notes.update(
        polarity=polarity,
        brightness=brightness,
        mean_l=mean_l,
        med_l=med_l,
        swatches=swatches,
    )
    return roles, dark_roles, notes


def violations(roles, polarity='dark', prefix=''):
    grounds = ('background', 'background_alt', 'surface', 'surface_alt')
    inks = ('accent', 'accent_bright', 'accent_alt', 'accent_alt_bright',
            'border_active', 'border_active_bright',
            'error', 'error_bright', 'warning', 'warning_bright',
            'success', 'success_bright', 'info', 'info_bright',
            *(f'extracted_{i + 1}' for i in range(EXTRACTED)))
    pairs = ([(t, g) for t in ('foreground', 'foreground_bright', 'foreground_muted') for g in grounds]
             + [(i, g) for i in inks for g in grounds[:2]]
             + list(ON_PAIRS))
    found = [f'{prefix}{a} on {prefix}{b} {contrast(roles[a], roles[b]):.2f}:1' for a, b in pairs
             if contrast(roles[a], roles[b]) < MIN_CONTRAST]
    if contrast(roles['selection'], roles['background']) < MIN_SELECTION_CONTRAST:
        found.append(f'{prefix}selection invisible on {prefix}background')
    for name in ('accent', 'accent_alt'):
        _, C, _ = lch_of(roles[name])
        if C > PIGMENT_MAX_C + 0.0005:
            found.append(f'{prefix}{name} chroma {C:.4f} exceeds mineral cap {PIGMENT_MAX_C}')
    for name, anchor in STATUS_ANCHORS:
        if delta_e(roles[name], roles['accent']) < MIN_ACCENT_DISTANCE:
            found.append(f'{prefix}{name} too close to {prefix}accent')
        _, C, h = lch_of(roles[name])
        if C < 0.08 or abs(hue_offset(h, anchor)) > STATUS_WINDOW:
            found.append(f'{prefix}{name} hue {h:.0f}° / C {C:.3f} outside its anchor')
    L = lch_of(roles['background'])[0]
    lo, hi = BACKGROUND_L[polarity]
    if not lo - 1e-9 <= L <= hi + 1e-9:
        found.append(f'{prefix}background L {L:.3f} outside {polarity} bounds [{lo}, {hi}]')
    # Verify ANSI readability: in Dark mode every ink slot (1..15) is >= 4.5:1; in Light mode
    # all 16 slots (including color0, color7, color15) must stay readable against light paper.
    ansi_inks = [f'color{i}' for i in (1, 2, 3, 4, 5, 6, 8, 9, 10, 11, 12, 13, 14)]
    ansi_inks += ['color7', 'color15'] if polarity == 'dark' else ['color0', 'color7', 'color15']
    for slot in ansi_inks:
        if contrast(roles[slot], roles['background']) < MIN_CONTRAST:
            found.append(f'{prefix}{slot} on {prefix}background {contrast(roles[slot], roles["background"]):.2f}:1')
    return found


def format_role(name, value):
    r, g, b = hex_rgb(value)
    h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
    return (f'{name}="{value}"\n{name}_rgb="{r},{g},{b}"\n{name}_strip="{value[1:]}"\n'
            f'{name}_hsl="{round(h * 360)},{round(s * 100, 1)}%,{round(l * 100, 1)}%"\n')


def format_semantic_env(roles, dark_roles, notes):
    header = (
        f'polarity="{notes["polarity"]}"\n'
        f'wallpaper_brightness="{notes["brightness"]:.4f}"\n'
        f'wallpaper_mean_l="{notes["mean_l"]:.4f}"\n'
        f'wallpaper_median_l="{notes["med_l"]:.4f}"\n'
        f'swatches="{",".join(notes["swatches"])}"\n'
    )
    body = ''.join(format_role(name, roles[name]) for name in ORDER)
    dark_body = ''.join(format_role(f'dark_{name}', dark_roles[name]) for name in DARK_ROLES)
    return header + body + dark_body


def main():
    if len(sys.argv) != 3:
        print('Usage: palette-interpreter.py <wallpaper> <semantic.env>', file=sys.stderr)
        return 1
    try:
        analysis = analyse_wallpaper(sys.argv[1])
        roles, dark_roles, notes = interpret(analysis)
    except (OSError, ValueError) as error:
        print(f'Error: {error}', file=sys.stderr)
        return 1
    found = violations(roles, notes['polarity'])
    if notes['polarity'] == 'light':
        found += violations(dark_roles, 'dark', prefix='dark_')
    if found:
        print('Error: palette guarantee broken (interpreter bug): ' + '; '.join(found), file=sys.stderr)
        return 2
    with open(sys.argv[2], 'w', encoding='utf-8') as handle:
        handle.write(format_semantic_env(roles, dark_roles, notes))
    seed_h, seed_c, seed_share = notes['seed']
    print(
        '[palette-interpreter] {} (L={:.3f}), {} families, seed {:.0f}° C {:.3f} over {:.0%}, '
        'accent {}, status {}'.format(
            notes['polarity'], notes['brightness'], notes['families'], seed_h, seed_c, seed_share,
            roles['accent'], ' '.join(f'{name}={notes[name]}' for name, _ in STATUS_ANCHORS),
        )
    )
    return 0


if __name__ == '__main__':
    sys.exit(main())
