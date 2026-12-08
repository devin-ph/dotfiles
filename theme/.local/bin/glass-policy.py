#!/usr/bin/env python3
"""Polarity-aware Surface Policy Generator (DESIGN.md §3.1, ADR-0014).

    glass-policy.py [--polarity light|dark] <semantic.env> <glass-policy.conf> <output.glass.env>

Computes deterministic, bounded Washi surface and Shoji veil parameters (opacity, paper grain,
scrim, shadow, borders, haze blur) from semantic.env polarity and palette signals, plus optional
manual overrides from glass-policy.conf. Preserves every legacy GLASS_* key mapped to the new
Washi/Shoji material values so existing templates continue validating without breakage.
"""

import argparse
import math
import os
import sys

POLARITY_THRESHOLD = 0.54
BLUR_VARIANTS = ("haze", "kawase", "gaussian", "none")


def parse_key_value(path):
    kv = {}
    if not os.path.exists(path):
        return kv
    with open(path, "r", encoding="utf-8") as handle:
        for line in handle:
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            key, value = line.split("=", 1)
            kv[key.strip().lower()] = value.strip().strip('"').strip("'")
    return kv


def parse_rgb(raw, fallback):
    try:
        rgb = [float(x.strip()) for x in raw.split(",")]
        if len(rgb) != 3 or not all(math.isfinite(x) and 0.0 <= x <= 255.0 for x in rgb):
            raise ValueError("Invalid RGB triplet")
        return rgb, True
    except Exception:
        return list(fallback), False


def resolve_polarity(cli_polarity, semantic, bg_lum):
    if cli_polarity in ("light", "dark"):
        return cli_polarity
    sem_polarity = semantic.get("polarity", "").lower()
    if sem_polarity in ("light", "dark"):
        return sem_polarity
    brightness_raw = semantic.get("wallpaper_brightness", "")
    if brightness_raw:
        try:
            brightness = float(brightness_raw)
            if math.isfinite(brightness):
                return "light" if brightness >= POLARITY_THRESHOLD else "dark"
        except ValueError:
            pass
    return "light" if bg_lum >= 0.50 else "dark"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--polarity", choices=("light", "dark"), default=None,
                        help="override polarity instead of reading it from semantic.env")
    parser.add_argument("semantic", help="path to semantic.env")
    parser.add_argument("policy", help="path to glass-policy.conf")
    parser.add_argument("output", help="path to output glass.env")
    args = parser.parse_args()

    if not os.path.exists(args.semantic):
        print(f"Error: semantic.env not found at {args.semantic}", file=sys.stderr)
        sys.exit(1)

    semantic = parse_key_value(args.semantic)
    policy = parse_key_value(args.policy)

    # 1. Parse palette signal
    bg_rgb, bg_ok = parse_rgb(semantic.get("background_rgb", "29,30,35"), (29.0, 30.0, 35.0))
    accent_rgb, accent_ok = parse_rgb(semantic.get("accent_rgb", "158,130,102"), (158.0, 130.0, 102.0))
    valid_signal = bg_ok and accent_ok and all(key in semantic for key in ("background_rgb", "accent_rgb"))

    lum = max(0.0, min(1.0, (0.2126 * bg_rgb[0] + 0.7152 * bg_rgb[1] + 0.0722 * bg_rgb[2]) / 255.0))
    chroma = max(0.0, min(1.0, (max(accent_rgb) - min(accent_rgb)) / 255.0))
    polarity = resolve_polarity(args.polarity, semantic, lum)

    if not valid_signal:
        print("[glass-policy] Warning: invalid palette signal; using baseline surface tiers", file=sys.stderr)

    # Mineral pigments sit around sRGB chroma 0.15-0.70; map cleanly to [0, 1] strength.
    strength = max(0.0, min(1.0, (chroma - 0.15) / 0.55)) if valid_signal else 0.5

    # 2. Polarity-aware Washi & Shoji surface defaults (DESIGN.md §3.1, calibrated live)
    if polarity == "light":
        auto_washi = round(0.82 + 0.04 * strength, 2)       # 0.82-0.86 (tactile paper, still breathes)
        auto_veil = round(0.72 + 0.05 * strength, 2)        # 0.72-0.77 (airy Shoji veil like Dark)
        auto_grain = 0.035
        auto_scrim = 0.44
        auto_shadow = 0.16
        auto_border = 0.22
        auto_border_active = 0.48
        auto_blur_variant = "haze"
        auto_blur_size = 8 if strength > 0.65 else (7 if strength > 0.25 else 6)  # 6-8
        auto_blur_passes = 3
        auto_blur_noise = 0.016
    else:
        auto_washi = round(0.88 + 0.04 * strength, 2)       # 0.88-0.92
        auto_veil = round(0.78 + 0.05 * strength, 2)        # 0.78-0.83
        auto_grain = 0.028
        auto_scrim = 0.36
        auto_shadow = 0.42
        auto_border = 0.18
        auto_border_active = 0.45
        auto_blur_variant = "haze"
        auto_blur_size = 7 if strength > 0.65 else (6 if strength > 0.25 else 5)  # 5-7
        auto_blur_passes = 3
        auto_blur_noise = 0.018

    # Legacy alias mapping: bg -> Shoji veil, popup -> Washi surface, surface -> midpoint.
    auto_bg = auto_veil
    auto_popup = auto_washi
    auto_surface = round((auto_veil + auto_washi) / 2.0, 2)

    # 3. Handle manual mode / individual overrides
    mode = policy.get("mode", "auto").lower()
    washi_val = auto_washi
    veil_val = auto_veil
    grain_val = auto_grain
    scrim_val = auto_scrim
    shadow_val = auto_shadow
    border_val = auto_border
    border_active_val = auto_border_active
    blur_variant_val = auto_blur_variant
    blur_size_val = auto_blur_size
    blur_passes_val = auto_blur_passes
    blur_noise_val = auto_blur_noise
    bg_val = auto_bg
    surface_val = auto_surface
    popup_val = auto_popup

    if mode == "manual":
        def parse_float_override(keys, default, min_val, max_val):
            if isinstance(keys, str):
                keys = [keys]
            for key in keys:
                val_str = policy.get(key, "")
                if val_str:
                    try:
                        value = float(val_str)
                        if not math.isfinite(value):
                            raise ValueError("Non-finite override")
                        if min_val <= value <= max_val:
                            return value
                        print(f"[glass-policy] Warning: {key}={value} out of bounds [{min_val}, {max_val}], clamping",
                              file=sys.stderr)
                        return max(min_val, min(max_val, value))
                    except ValueError:
                        print(f"[glass-policy] Warning: invalid float for {key}='{val_str}', using {default}",
                              file=sys.stderr)
                        return default
            return default

        def parse_int_override(keys, default, min_val, max_val):
            if isinstance(keys, str):
                keys = [keys]
            for key in keys:
                val_str = policy.get(key, "")
                if val_str:
                    try:
                        value = int(val_str)
                        if min_val <= value <= max_val:
                            return value
                        print(f"[glass-policy] Warning: {key}={value} out of bounds [{min_val}, {max_val}], clamping",
                              file=sys.stderr)
                        return max(min_val, min(max_val, value))
                    except ValueError:
                        print(f"[glass-policy] Warning: invalid int for {key}='{val_str}', using {default}",
                              file=sys.stderr)
                        return default
            return default

        washi_val = parse_float_override(["washi_alpha", "popup_alpha", "alpha_popup"], auto_washi, 0.70, 1.00)
        veil_val = parse_float_override(["veil_alpha", "bg_alpha", "alpha_bg"], auto_veil, 0.40, 1.00)
        grain_val = parse_float_override(["grain_opacity"], auto_grain, 0.00, 0.15)
        scrim_val = parse_float_override(["scrim_alpha"], auto_scrim, 0.10, 0.85)
        shadow_val = parse_float_override(["shadow_alpha"], auto_shadow, 0.05, 0.80)
        border_val = parse_float_override(["border_alpha"], auto_border, 0.05, 0.60)
        border_active_val = parse_float_override(["border_active_alpha"], auto_border_active, 0.15, 1.00)
        blur_size_val = parse_int_override(["blur_size"], auto_blur_size, 1, 12)
        blur_passes_val = parse_int_override(["blur_passes"], auto_blur_passes, 1, 5)
        blur_noise_val = parse_float_override(["blur_noise"], auto_blur_noise, 0.00, 0.10)
        raw_variant = policy.get("blur_variant", "").lower()
        if raw_variant:
            if raw_variant in BLUR_VARIANTS:
                blur_variant_val = raw_variant
            else:
                print(f"[glass-policy] Warning: unknown blur_variant='{raw_variant}', using {auto_blur_variant}",
                      file=sys.stderr)

        bg_val = parse_float_override(["bg_alpha", "alpha_bg"], veil_val, 0.40, 1.00)
        popup_val = parse_float_override(["popup_alpha", "alpha_popup"], washi_val, 0.70, 1.00)
        surface_val = parse_float_override(["surface_alpha", "alpha_surface"],
                                           round((bg_val + popup_val) / 2.0, 2), 0.40, 1.00)

    # 4. Generate glass.env with new Washi/Shoji surface policy tokens and legacy GLASS_* aliases
    discord_alpha = 1.0 - math.sqrt(max(0.0, 1.0 - bg_val))
    spotify_alpha = min(1.0, surface_val + 0.05)

    lines = [
        "# Generated by theme-update (Washi & Shoji Surface Policy)",
        f"# Signal: polarity={polarity}, luminance={lum:.3f}, chroma={chroma:.3f}, mode={mode}",
        # New polarity-aware Surface Policy tokens (DESIGN.md §3.1)
        f"WASHI_ALPHA={washi_val:.2f}",
        f"VEIL_ALPHA={veil_val:.2f}",
        f"GRAIN_OPACITY={grain_val:.3f}",
        f"SCRIM_ALPHA={scrim_val:.2f}",
        f"SHADOW_ALPHA={shadow_val:.2f}",
        f"BORDER_ALPHA={border_val:.2f}",
        f"BORDER_ACTIVE_ALPHA={border_active_val:.2f}",
        f"BLUR_VARIANT={blur_variant_val}",
        f"BLUR_SIZE={blur_size_val}",
        f"BLUR_PASSES={blur_passes_val}",
        f"BLUR_NOISE={blur_noise_val:.3f}",
        # Legacy aliases preserved for existing templates until Layers 2/3 migrate
        f"GLASS_BG_ALPHA={bg_val:.2f}",
        f"GLASS_SURFACE_ALPHA={surface_val:.2f}",
        f"GLASS_POPUP_ALPHA={popup_val:.2f}",
        f"GLASS_ALPHA_SURFACE={surface_val:.2f}",
        f"GLASS_ALPHA_POPUP={popup_val:.2f}",
        f"GLASS_BLUR_SIZE={blur_size_val}",
        f"GLASS_BLUR_PASSES={blur_passes_val}",
        f"GLASS_DISCORD_ALPHA={discord_alpha:.2f}",
        f"GLASS_SPOTIFY_ALPHA={spotify_alpha:.2f}",
    ]

    with open(args.output, "w", encoding="utf-8") as handle:
        handle.write("\n".join(lines) + "\n")

    print(
        f"[glass-policy] polarity={polarity} mode={mode} lum={lum:.3f} chroma={chroma:.3f} "
        f"washi={washi_val:.2f} veil={veil_val:.2f} blur={blur_variant_val}/{blur_size_val}x{blur_passes_val}",
        file=sys.stderr,
    )


if __name__ == "__main__":
    main()
