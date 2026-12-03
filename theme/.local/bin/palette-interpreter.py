#!/usr/bin/env python3
"""Palette interpreter v3: wallpaper -> semantic palette (ADR-0001, ADR-0012).

    palette-interpreter.py <wallpaper> <semantic.env>

The wallpaper is read as the screen shows it (cropped to 16:9 to cover, as awww does) and its
pixels are grouped into hue families: pixels with chroma >= FAMILY_MIN_C whose hues lie within
FAMILY_SPAN of each other. Each family carries its share of the image's area, a vivid chroma (the
75th percentile of its pixels'), the lightness of its vivid pixels and its hue. Families are ranked
by area x chroma, so a colour that covers the image outranks a vivid detail.

Output is every role as ROLE="#rrggbb" plus ROLE_rgb, ROLE_strip and ROLE_hsl forms. All colour
math is OKLCH/OKLab; Pillow (a theme dependency already) only reads the image. The desktop is
always dark (ADR-0002).

  - The seed is the first family (for a muted wallpaper with none, its strongest tint of
    chroma >= TINT_MIN_C): accent is it, lifted to read. Grounds (background L 0.19,
    then GROUND_STEP up) take its hue at a whisper of chroma; foreground is a near-white of it.
  - accent_alt, border_active, selection and extracted_1..6 are the next families in rank, at
    their own chroma (selection at L 0.68 for its fill). A wallpaper with fewer families falls
    back to tones of the seed: an analogous hue for accent_alt, a darker accent for
    border_active, a paler one for selection.
  - status roles (error 25°, warning 80°, success 145°, info 235°): a family within ±20° of the
    anchor with chroma >= 0.10 that is not already an accent, otherwise synthesised at L 0.74,
    C = clamp(seed C, 0.11, 0.14) with the hue pulled up to 12° toward the seed; always OKLab
    ΔE >= 0.08 from the accent.

Readability is met by construction:
  - foreground, foreground_muted: >= 4.5:1 on every ground.
  - coloured ink (accent*, border_active*, foreground_bright, status roles and their brights,
    extracted_*): >= 4.5:1 on background and background_alt.
  - on_accent, on_selection, on_error: >= 4.5:1 on their role; selection >= 3:1 on background.

The palette is checked against these guarantees before it is written; a violation is a bug in
this file and exits 2 rather than shipping an unreadable palette.
"""
import colorsys
import math
import sys

from PIL import Image, ImageOps, UnidentifiedImageError

MIN_CONTRAST = 4.5
MIN_SELECTION_CONTRAST = 3.0
MIN_ACCENT_DISTANCE = 0.08
BACKGROUND_L = (0.16, 0.24)
GROUND_L = 0.19
GROUND_STEP = 0.03
GROUND_MAX_C = 0.016        # grounds take the seed's hue at most at this chroma (a third of it)
CHROMATIC_C = 0.03          # a seed at least this chromatic tints status hues
STATUS_ANCHORS = (('error', 25.0), ('warning', 80.0), ('success', 145.0), ('info', 235.0))
STATUS_WINDOW = 20.0
STATUS_PULL = 12.0
STATUS_MIN_C = 0.10         # a family needs this much chroma to read as its state
STATUS_L = 0.74
STATUS_C = (0.11, 0.14)     # first 0.08-0.14; below 0.11 red reads pink and amber beige
STATUS_MAX_C = 0.18
STATUS_TAKEN = 8.0          # degrees: a family this near an accent's hue is that accent
BRIGHT_STEP = 0.08
EXTRACTED = 6
SELECTION_L = 0.68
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
# Margins so the guarantees survive rounding to 8-bit channels.
CONTRAST_TARGET = MIN_CONTRAST + 0.05
DISTANCE_TARGET = MIN_ACCENT_DISTANCE + 0.005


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

    def linear(chroma):
        return lab_linear(L, chroma * math.cos(math.radians(h)), chroma * math.sin(math.radians(h)))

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


# -- construction ---------------------------------------------------------------------------

def lift(value, grounds, target=CONTRAST_TARGET):
    """Raise OKLCH lightness (hue and chroma kept where sRGB allows) until value reaches target
    on every ground. Grounds are dark, so lighter only ever reads better; white always works."""
    if all(contrast(value, g) >= target for g in grounds):
        return value
    L, C, h = lch_of(value)
    low, high = L, 1.0
    for _ in range(30):
        middle = (low + high) / 2
        if all(contrast(lch(middle, C, h), g) >= target for g in grounds):
            high = middle
        else:
            low = middle
    found = lch(high, C, h)
    return found if all(contrast(found, g) >= target for g in grounds) else '#ffffff'


def ink_on(ground):
    """Text colour for content drawn on ground: a dark ink of the ground's hue when it reads,
    otherwise a light one; black or white always reaches 4.58:1 on any colour."""
    _, C, h = lch_of(ground)
    dark = [lch(L, min(C, 0.03), h) for L in (0.18, 0.12, 0.06)] + ['#000000']
    light = [lch(L, min(C, 0.02), h) for L in (0.97,)] + ['#ffffff']
    prefer_dark = contrast('#000000', ground) >= contrast('#ffffff', ground)
    for candidate in (dark + light) if prefer_dark else (light + dark):
        if contrast(candidate, ground) >= CONTRAST_TARGET:
            return candidate
    return '#000000' if prefer_dark else '#ffffff'


def brighter(value, grounds):
    L, C, h = lch_of(value)
    return lift(lch(min(L + BRIGHT_STEP, 0.95), C, h), grounds)


# -- reading the wallpaper ------------------------------------------------------------------

def pixels(path):
    """[(share, L, C, h)] of the wallpaper as shown, its channels quantised to 6 bits."""
    try:
        with Image.open(path) as image:
            image.draft('RGB', (SAMPLE[0] * 2, SAMPLE[1] * 2))  # JPEG: decode at a reduced scale
            image = image.convert('RGB')
            # Other formats decode whole: a box reduction first makes the resampling ~10x cheaper.
            image = image.reduce(max(1, min(image.width // (SAMPLE[0] * 2), image.height // (SAMPLE[1] * 2))))
            image = ImageOps.fit(image, SAMPLE, Image.Resampling.LANCZOS)
    except (UnidentifiedImageError, Image.DecompressionBombError) as error:
        raise ValueError(f'cannot read {path}: {error}') from None
    counts = image.point(lambda v: v & 0xFC).getcolors(SAMPLE[0] * SAMPLE[1])
    total = SAMPLE[0] * SAMPLE[1]
    return [(n / total, *lch_lab(*lab_rgb((r + 2, g + 2, b + 2)))) for n, (r, g, b) in counts]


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
    """Hue families ranked by area x chroma: [{share, L, C, h}]. Pixels join the first family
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


def wallpaper_families(path):
    """The wallpaper's families; for a muted one (fog, a grey sea) its faint tints, so the theme
    keeps the image's hue at the image's low chroma. Tints never become accent_alt and the like:
    those take families of FAMILY_MIN_C."""
    px = pixels(path)
    return families(px) or families(px, TINT_MIN_C)


# -- interpretation -------------------------------------------------------------------------

def interpret(fams):
    roles, notes = {}, {}
    if fams:
        seed = dict(fams[0])
        if seed['share'] < SEED_MIN_SHARE:
            seed['C'] = min(seed['C'], SEED_DETAIL_C)
    else:
        seed = {'L': 0.7, 'C': 0.0, 'h': 250.0}
    sL, sC, sh = seed['L'], seed['C'], seed['h']
    others = [f for f in fams[1:] if f['C'] >= FAMILY_MIN_C]

    # Grounds and text: the seed's hue at a whisper of chroma.
    C0 = min(GROUND_MAX_C, sC / 3)
    grounds = ('background', 'background_alt', 'surface', 'surface_alt')
    for step, name in enumerate(grounds):
        roles[name] = lch(GROUND_L + step * GROUND_STEP, C0, sh)
    roles['shadow'] = lch(0.06, min(C0, 0.02), sh)
    bg = roles['background']
    every_ground = [roles[g] for g in grounds]
    ink_grounds = [bg, roles['background_alt']]
    roles['foreground'] = lift(lch(0.93, min(0.012, sC * 0.1), sh), every_ground)
    fL, fC, fh = lch_of(roles['foreground'])
    roles['foreground_bright'] = lift(lch(min(fL + 0.05, 0.99), fC, fh), ink_grounds)
    roles['foreground_muted'] = lift(mix(roles['foreground'], bg, 0.35), every_ground)

    # Accents: the seed, then the next families by rank, else tones of the seed.
    roles['accent'] = lift(lch(sL, sC, sh), ink_grounds)
    aL, aC, ah = lch_of(roles['accent'])
    second = next((f for f in others if abs(hue_offset(f['h'], sh)) >= FAMILY_SPAN), None)
    if second:
        accent_alt = lch(second['L'], second['C'], second['h'])
    else:
        toward = others[0]['h'] if others else sh + ANALOGOUS
        turn = ANALOGOUS if hue_offset(sh, toward) >= 0 else -ANALOGOUS
        accent_alt = lch(min(0.85, aL + 0.06), sC * 0.8, (sh + turn) % 360)
    roles['accent_alt'] = lift(accent_alt, ink_grounds)
    rest = [f for f in others if f is not second]
    if rest:
        border_active = lch(rest[0]['L'], rest[0]['C'], rest[0]['h'])
    else:
        border_active = lch(aL - 0.06, aC * 0.9, ah)
    roles['border_active'] = lift(border_active, ink_grounds)
    selection = (lch(SELECTION_L, rest[1]['C'], rest[1]['h']) if len(rest) > 1
                 else lch(SELECTION_L, sC * 0.55, sh))
    roles['selection'] = lift(selection, [bg], MIN_SELECTION_CONTRAST + 0.05)
    for name in ('accent', 'accent_alt', 'border_active'):
        roles[name + '_bright'] = brighter(roles[name], ink_grounds)
    roles['border'] = lch(GROUND_L + 0.24, min(0.05, max(C0, sC * 0.3)), sh)

    # Extracted: the families in rank, readable, nothing else changed; tones of the seed when
    # the wallpaper has none.
    pool = [f for f in fams if f['C'] >= FAMILY_MIN_C][:EXTRACTED]
    extracted = ([lch(f['L'], f['C'], f['h']) for f in pool] if pool else
                 [lch(0.78, sC * 0.8, (sh + d) % 360) for d in (0, 40, -40, 20, -20)] + [roles['accent_alt']])
    for index in range(EXTRACTED):
        roles[f'extracted_{index + 1}'] = lift(extracted[index % len(extracted)], ink_grounds)

    # Status roles. A family already serving as an accent is not reused for a state.
    taken = [sh] + [f['h'] for f in (second, rest[0] if rest else None) if f]
    for name, anchor in STATUS_ANCHORS:
        near = [f for f in fams if f['C'] >= STATUS_MIN_C
                and all(abs(hue_offset(f['h'], t)) > STATUS_TAKEN for t in taken)
                and abs(hue_offset(f['h'], anchor)) <= STATUS_WINDOW]
        if near:
            pick = max(near, key=lambda f: f['share'])
            preferred = (pick['L'], min(pick['C'], STATUS_MAX_C), pick['h'])
            notes[name] = 'family'
        else:
            pull = max(-STATUS_PULL, min(STATUS_PULL, hue_offset(anchor, sh))) if sC >= CHROMATIC_C else 0.0
            preferred = (STATUS_L, max(STATUS_C[0], min(STATUS_C[1], sC)), (anchor + pull) % 360)
            notes[name] = 'synth'
        roles[name] = status_colour(preferred, anchor, roles['accent'], ink_grounds)
        roles[name + '_bright'] = brighter(roles[name], ink_grounds)

    roles['on_accent'] = ink_on(roles['accent'])
    roles['on_selection'] = ink_on(roles['selection'])
    roles['on_error'] = ink_on(roles['error'])
    notes['families'] = len(fams)
    notes['seed'] = (sh, sC, fams[0]['share'] if fams else 0.0)
    return roles, notes


def status_colour(preferred, anchor, accent, grounds):
    """The colour nearest preferred (OKLab) that reads on grounds, keeps its hue within the
    anchor's window and its chroma visible, and stands ΔE >= 0.08 away from the accent."""
    L, C, h = preferred

    def acceptable(colour):
        cL, cC, ch = lch_of(colour)
        return (all(contrast(colour, g) >= CONTRAST_TARGET for g in grounds)
                and delta_e(colour, accent) >= DISTANCE_TARGET
                and cC >= STATUS_C[0] * 0.75
                and abs(hue_offset(ch, anchor)) <= STATUS_WINDOW - 1)
    first = lift(lch(L, C, h), grounds)
    if acceptable(first):
        return first
    target = lab_of(first)
    best, best_distance = None, math.inf
    for dh in range(-int(STATUS_WINDOW) + 2, int(STATUS_WINDOW) - 1, 2):
        for step in range(0, 41):
            for chroma in (C, 0.10, 0.14, 0.18):
                colour = lch(0.55 + step * 0.01, chroma, (anchor + dh) % 360)
                distance = math.dist(lab_of(colour), target)
                if distance < best_distance and acceptable(colour):
                    best, best_distance = colour, distance
    if best is None:  # unreachable: L alone spans 0.40 while the accent is one point
        raise RuntimeError(f'no status colour near {anchor}° fits the guarantees')
    return best


def violations(roles):
    grounds = ('background', 'background_alt', 'surface', 'surface_alt')
    inks = ('foreground_bright', 'accent', 'accent_bright', 'accent_alt', 'accent_alt_bright',
            'border_active', 'border_active_bright', 'error', 'error_bright', 'warning',
            'warning_bright', 'success', 'success_bright', 'info', 'info_bright',
            *(f'extracted_{i + 1}' for i in range(EXTRACTED)))
    pairs = ([(t, g) for t in ('foreground', 'foreground_muted') for g in grounds]
             + [(i, g) for i in inks for g in grounds[:2]]
             + [('on_accent', 'accent'), ('on_selection', 'selection'), ('on_error', 'error')])
    found = [f'{a} on {b} {contrast(roles[a], roles[b]):.2f}:1' for a, b in pairs
             if contrast(roles[a], roles[b]) < MIN_CONTRAST]
    if contrast(roles['selection'], roles['background']) < MIN_SELECTION_CONTRAST:
        found.append('selection invisible on background')
    for name, anchor in STATUS_ANCHORS:
        if delta_e(roles[name], roles['accent']) < MIN_ACCENT_DISTANCE:
            found.append(f'{name} too close to accent')
        _, C, h = lch_of(roles[name])
        if C < 0.08 or abs(hue_offset(h, anchor)) > STATUS_WINDOW:
            found.append(f'{name} hue {h:.0f}° outside its anchor')
    L = lch_of(roles['background'])[0]
    if not BACKGROUND_L[0] - 1e-9 <= L <= BACKGROUND_L[1] + 1e-9:
        found.append(f'background L {L:.3f}')
    return found


ORDER = ('background', 'background_alt', 'surface', 'surface_alt', 'foreground', 'foreground_muted',
         'foreground_bright', 'accent', 'accent_bright', 'accent_alt', 'accent_alt_bright', 'border',
         'border_active', 'border_active_bright', 'selection', 'success', 'success_bright', 'warning',
         'warning_bright', 'error', 'error_bright', 'info', 'info_bright', 'on_accent', 'on_selection',
         'on_error', 'shadow', *(f'extracted_{i + 1}' for i in range(EXTRACTED)))


def format_role(name, value):
    r, g, b = hex_rgb(value)
    h, l, s = colorsys.rgb_to_hls(r / 255, g / 255, b / 255)
    return (f'{name}="{value}"\n{name}_rgb="{r},{g},{b}"\n{name}_strip="{value[1:]}"\n'
            f'{name}_hsl="{round(h * 360)},{round(s * 100, 1)}%,{round(l * 100, 1)}%"\n')


def main():
    if len(sys.argv) != 3:
        print('Usage: palette-interpreter.py <wallpaper> <semantic.env>', file=sys.stderr)
        return 1
    try:
        roles, notes = interpret(wallpaper_families(sys.argv[1]))
    except (OSError, ValueError) as error:
        print(f'Error: {error}', file=sys.stderr)
        return 1
    if found := violations(roles):
        print('Error: palette guarantee broken (interpreter bug): ' + '; '.join(found), file=sys.stderr)
        return 2
    with open(sys.argv[2], 'w') as handle:
        handle.write(''.join(format_role(name, roles[name]) for name in ORDER))
    seed_h, seed_c, seed_share = notes['seed']
    print('[palette-interpreter] {} families, seed {:.0f}° C {:.3f} over {:.0%}, accent {}, status {}'.format(
        notes['families'], seed_h, seed_c, seed_share, roles['accent'],
        ' '.join(f'{name}={notes[name]}' for name, _ in STATUS_ANCHORS)))
    return 0


if __name__ == '__main__':
    sys.exit(main())
