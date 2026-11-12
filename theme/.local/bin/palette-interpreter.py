#!/usr/bin/env python3
"""Palette interpreter v2: Wallust raw palette -> semantic palette (spec: Palette interpreter).

    palette-interpreter.py <raw.env> <semantic.env>

Input is Wallust's __RAW__ line (color0..color15|background|foreground). Output is every role
as ROLE="#rrggbb" plus ROLE_rgb, ROLE_strip and ROLE_hsl forms.

All colour math is OKLCH/OKLab (ADR-0001), with no dependency beyond the standard library.
The desktop is always dark (ADR-0002). Every readability pair is met by construction, so
consumers' validators can never refuse a built palette:

  - background: L clamped to 0.16-0.24; background_alt, surface, surface_alt step up evenly by
    GROUND_STEP at the background's chroma and hue.
  - foreground, foreground_muted: >= 4.5:1 on every ground.
  - coloured ink (accent*, border_active*, foreground_bright, status roles and their brights):
    >= 4.5:1 on background and background_alt.
  - on_accent, on_selection, on_error: >= 4.5:1 on their role.
  - extracted_1..extracted_6: Wallust's distinct raw colours in its own order, lifted in
    lightness only (hue and chroma kept) to read on background and background_alt. They name no
    purpose: consumers that want more than the accents pick from them (the UI host's tones).
    Fewer than six distinct colours repeat from the start, so the set always has six.
  - status roles (error 25°, warning 80°, success 145°, info 235°): a raw colour within ±20° of
    the anchor with chroma >= 0.10, otherwise synthesised at L 0.74, C = clamp(accent C, 0.11,
    0.14) (the spec's 0.08 floor was raised; see its Change Log) with the hue pulled up to 12°
    toward the accent; always OKLab ΔE >= 0.08 from the accent.

The palette is checked against these guarantees before it is written; a violation is a bug in
this file and exits 2 rather than shipping an unreadable palette.
"""
import colorsys
import math
import sys

MIN_CONTRAST = 4.5
MIN_SELECTION_CONTRAST = 3.0
MIN_ACCENT_DISTANCE = 0.08
BACKGROUND_L = (0.16, 0.24)
BACKGROUND_MARGIN = 0.004   # 8-bit rounding moves a dark grey by about 0.003 in L
GROUND_STEP = 0.03
BACKGROUND_MAX_C = 0.035
ACHROMATIC_C = 0.012        # below this a raw colour's hue is noise (Wallust drifts by one in a channel)
RELIABLE_HUE_L = 0.12      # darker than this, a raw background's hue is noise too
CHROMATIC_C = 0.03          # an accent at least this chromatic tints status hues and grounds
STATUS_ANCHORS = (('error', 25.0), ('warning', 80.0), ('success', 145.0), ('info', 235.0))
STATUS_WINDOW = 20.0
STATUS_PULL = 12.0
STATUS_MIN_C = 0.10         # a raw candidate needs this much chroma to read as its state
STATUS_L = 0.74
STATUS_C = (0.11, 0.14)     # spec said 0.08-0.14; below 0.11 red reads pink and amber beige (Change Log)
STATUS_MAX_C = 0.18
BRIGHT_STEP = 0.08
EXTRACTED = 6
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


def lab_of(value):
    r, g, b = (to_linear(c) for c in hex_rgb(value))
    l = 0.4122214708 * r + 0.5363325363 * g + 0.0514459929 * b
    m = 0.2119034982 * r + 0.6806995451 * g + 0.1073969566 * b
    s = 0.0883024619 * r + 0.2817188376 * g + 0.6299787005 * b
    l, m, s = (math.copysign(abs(x) ** (1 / 3), x) for x in (l, m, s))
    return (0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s,
            1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s,
            0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s)


def lab_linear(L, a, b):
    l = (L + 0.3963377774 * a + 0.2158037573 * b) ** 3
    m = (L - 0.1055613458 * a - 0.0638541728 * b) ** 3
    s = (L - 0.0894841775 * a - 1.2914855480 * b) ** 3
    return (4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s,
            -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s,
            -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s)


def lch_of(value):
    L, a, b = lab_of(value)
    return L, math.hypot(a, b), math.degrees(math.atan2(b, a)) % 360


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


def parse(path):
    raw = None
    with open(path) as handle:
        for line in handle:
            if line.startswith('__RAW__='):
                raw = line.strip().split('=', 1)[1].strip('"\'')
                break
    if not raw:
        raise ValueError('__RAW__ not found in input')
    parts = raw.split('|')
    if len(parts) < 18:
        raise ValueError('invalid __RAW__ format (needs 18 colours)')
    colours = [hex_rgb(c) and '#' + c.strip().lstrip('#').lower() for c in parts[:18]]
    return colours[:16], colours[16], colours[17]


def interpret(palette16, raw_background, raw_foreground):
    roles, notes = {}, {}
    # Distinct raw colours in Wallust's order (determinism), never the raw background itself.
    candidates = []
    for colour in palette16:
        if all(delta_e(colour, other) >= 0.02 for other in candidates + [raw_background]):
            candidates.append(colour)

    # Accent: the most chromatic raw colour that is not near-black (it is lifted to read).
    def accent_score(colour):
        L, C, _ = lch_of(colour)
        return C * min(1.0, L / 0.5)
    pool = sorted(candidates, key=accent_score, reverse=True)
    accent_raw = pool[0] if pool else raw_foreground
    _, accent_c, accent_h = lch_of(accent_raw)
    chromatic = accent_c >= CHROMATIC_C

    # Grounds. The hue of a near-black or near-grey raw background is noise (Wallust's cached
    # and uncached runs differ by one in a channel there), so it takes the accent's hue at a
    # whisper of chroma instead; drift cannot swing the hue of every surface.
    L, C, h = lch_of(raw_background)
    if C < ACHROMATIC_C or L < RELIABLE_HUE_L:
        C, h = (min(0.016, accent_c / 3), accent_h) if chromatic else (0.0, accent_h)
    C = min(C, BACKGROUND_MAX_C)
    L = max(BACKGROUND_L[0] + BACKGROUND_MARGIN, min(BACKGROUND_L[1] - BACKGROUND_MARGIN, L))
    grounds = ('background', 'background_alt', 'surface', 'surface_alt')
    for step, name in enumerate(grounds):
        roles[name] = lch(round(L + step * GROUND_STEP, 4), C, h)
    roles['shadow'] = lch(0.06, min(C, 0.02), h)
    bg = roles['background']
    every_ground = [roles[g] for g in grounds]
    ink_grounds = [bg, roles['background_alt']]

    # Text.
    fL, fC, fh = lch_of(raw_foreground)
    roles['foreground'] = lift(lch(max(0.88, min(0.96, fL)), min(fC, 0.03), fh), every_ground)
    fL, fC, fh = lch_of(roles['foreground'])
    roles['foreground_bright'] = lift(lch(min(fL + 0.05, 0.99), fC, fh), ink_grounds)
    roles['foreground_muted'] = lift(mix(roles['foreground'], bg, 0.35), every_ground)

    # Accents.
    roles['accent'] = lift(accent_raw, ink_grounds)
    remaining = [c for c in pool[1:] if delta_e(c, accent_raw) >= MIN_ACCENT_DISTANCE]

    def far_hue(colour):
        _, C2, h2 = lch_of(colour)
        return C2 >= CHROMATIC_C and (not chromatic or abs(hue_offset(h2, accent_h)) >= 40)
    alternates = [c for c in remaining if far_hue(c)] or remaining
    if alternates:
        accent_alt_raw = alternates[0]
        remaining.remove(accent_alt_raw)
    else:
        aL, aC, ah = lch_of(roles['accent'])
        accent_alt_raw = lch(aL + 0.12 if aL < 0.8 else aL - 0.12, aC, ah)
    roles['accent_alt'] = lift(accent_alt_raw, ink_grounds)
    remaining = [c for c in remaining if delta_e(c, roles['accent_alt']) >= 0.05]
    border_active_raw = remaining.pop(0) if remaining else None
    roles['border_active'] = (lift(border_active_raw, ink_grounds) if border_active_raw
                              else brighter(roles['accent'], ink_grounds))
    for name in ('accent', 'accent_alt', 'border_active'):
        roles[name + '_bright'] = brighter(roles[name], ink_grounds)
    border_c = min(0.04, max(C, accent_c * 0.3))
    roles['border'] = lch(L + 0.24, border_c, accent_h if chromatic else h)

    # Selection: a highlight behind selected rows, in the wallpaper's colours, with its own ink.
    def selection_score(colour):
        sL, sC, _ = lch_of(colour)
        return sC - abs(sL - 0.68)
    choices = sorted([c for c in remaining if delta_e(c, roles['accent']) >= 0.05], key=selection_score, reverse=True)
    if choices:
        selection = choices[0]
    else:
        aL, aC, ah = lch_of(roles['accent'])
        selection = lch(min(0.85, max(0.6, aL - 0.06)), aC * 0.7, ah)
    roles['selection'] = lift(selection, [bg], MIN_SELECTION_CONTRAST + 0.05)

    # Status roles.
    # A raw colour already serving as an accent is not reused for a state.
    accent = roles['accent']
    taken = {accent_raw, accent_alt_raw, border_active_raw}
    for name, anchor in STATUS_ANCHORS:
        near = [c for c in palette16 if c not in taken and lch_of(c)[1] >= STATUS_MIN_C
                and abs(hue_offset(lch_of(c)[2], anchor)) <= STATUS_WINDOW]
        if near:
            pick = max(near, key=lambda c: (lch_of(c)[1], -abs(hue_offset(lch_of(c)[2], anchor))))
            sL, sC, sh = lch_of(pick)
            preferred = (sL, min(sC, STATUS_MAX_C), sh)
            notes[name] = 'raw'
        else:
            pull = max(-STATUS_PULL, min(STATUS_PULL, hue_offset(anchor, accent_h))) if chromatic else 0.0
            preferred = (STATUS_L, max(STATUS_C[0], min(STATUS_C[1], accent_c)), (anchor + pull) % 360)
            notes[name] = 'synth'
        roles[name] = status_colour(preferred, anchor, accent, ink_grounds)
        roles[name + '_bright'] = brighter(roles[name], ink_grounds)

    # Extracted colours: every distinct raw colour, readable, nothing else changed.
    chromatic_raw = [c for c in candidates if delta_e(c, raw_foreground) >= 0.04] or [accent_raw]
    for index in range(EXTRACTED):
        roles[f'extracted_{index + 1}'] = lift(chromatic_raw[index % len(chromatic_raw)], ink_grounds)

    roles['on_accent'] = ink_on(roles['accent'])
    roles['on_selection'] = ink_on(roles['selection'])
    roles['on_error'] = ink_on(roles['error'])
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
        print('Usage: palette-interpreter.py <raw.env> <semantic.env>', file=sys.stderr)
        return 1
    try:
        roles, notes = interpret(*parse(sys.argv[1]))
    except (OSError, ValueError) as error:
        print(f'Error: {error}', file=sys.stderr)
        return 1
    if found := violations(roles):
        print('Error: palette guarantee broken (interpreter bug): ' + '; '.join(found), file=sys.stderr)
        return 2
    with open(sys.argv[2], 'w') as handle:
        handle.write(''.join(format_role(name, roles[name]) for name in ORDER))
    print('[palette-interpreter] background L {:.3f}, accent {}, status {}'.format(
        lch_of(roles['background'])[0], roles['accent'],
        ' '.join(f'{name}={notes[name]}' for name, _ in STATUS_ANCHORS)))
    return 0


if __name__ == '__main__':
    sys.exit(main())
