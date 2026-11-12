#!/usr/bin/env python3
"""
Wallust Glass Policy Generator
Computes deterministic, bounded glass alpha and blur parameters from semantic.env
and optional manual overrides from glass-policy.conf.
"""

import sys
import os
import math

def parse_key_value(path):
    kv = {}
    if not os.path.exists(path):
        return kv
    with open(path, "r", encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith("#") or "=" not in line:
                continue
            k, v = line.split("=", 1)
            kv[k.strip().lower()] = v.strip().strip('"').strip("'")
    return kv

def main():
    if len(sys.argv) < 4:
        print("Usage: glass-policy.py <semantic.env> <glass-policy.conf> <output.glass.env>", file=sys.stderr)
        sys.exit(1)

    semantic_path = sys.argv[1]
    policy_path = sys.argv[2]
    output_path = sys.argv[3]

    if not os.path.exists(semantic_path):
        print(f"Error: semantic.env not found at {semantic_path}", file=sys.stderr)
        sys.exit(1)

    semantic = parse_key_value(semantic_path)
    policy = parse_key_value(policy_path)

    # 1. Parse palette signal
    valid_signal = all(key in semantic for key in ("background_rgb", "accent_rgb"))
    bg_raw = semantic.get("background_rgb", "29,30,35")
    try:
        bg_rgb = [float(x.strip()) for x in bg_raw.split(",")]
        if len(bg_rgb) != 3 or not all(math.isfinite(x) and 0 <= x <= 255 for x in bg_rgb):
            raise ValueError("Invalid background RGB")
    except Exception:
        bg_rgb = [29.0, 30.0, 35.0]
        valid_signal = False

    accent_raw = semantic.get("accent_rgb", "158,130,102")
    try:
        accent_rgb = [float(x.strip()) for x in accent_raw.split(",")]
        if len(accent_rgb) != 3 or not all(math.isfinite(x) and 0 <= x <= 255 for x in accent_rgb):
            raise ValueError("Invalid accent RGB")
    except Exception:
        accent_rgb = [158.0, 130.0, 102.0]
        valid_signal = False

    # Perceived relative luminance (Rec. 709 coefficients)
    lum = (0.2126 * bg_rgb[0] + 0.7152 * bg_rgb[1] + 0.0722 * bg_rgb[2]) / 255.0
    lum = max(0.0, min(1.0, lum))

    # Accent chroma metric
    chroma = (max(accent_rgb) - min(accent_rgb)) / 255.0
    chroma = max(0.0, min(1.0, chroma))

    # 2. Conservative material strength from the existing accent-chroma signal.
    # Semantic background luma is dark-palette-normalized, not image brightness.
    strength = max(0.0, min(1.0, (chroma - 0.35) / 0.65)) if valid_signal else 0.0
    if not valid_signal:
        print("[glass-policy] Warning: invalid palette signal; using baseline alpha tiers", file=sys.stderr)
    auto_bg = round(0.70 + 0.04 * strength, 2)
    auto_surface = round(auto_bg + 0.04, 2)
    auto_popup = 0.90

    # Wallpaper complexity adaptation primarily affects blur radius
    if chroma > 0.35 or lum > 0.40:
        auto_blur_size = 5
    elif chroma < 0.15 and lum < 0.15:
        auto_blur_size = 3
    else:
        auto_blur_size = 4

    auto_blur_passes = 3

    # 3. Handle manual mode / individual overrides
    mode = policy.get("mode", "auto").lower()
    bg_val = auto_bg
    surface_val = auto_surface
    popup_val = auto_popup
    blur_size_val = auto_blur_size
    blur_passes_val = auto_blur_passes

    if mode == "manual":
        def parse_float_override(keys, default, min_val, max_val):
            if isinstance(keys, str):
                keys = [keys]
            for key in keys:
                val_str = policy.get(key, "")
                if val_str:
                    try:
                        v = float(val_str)
                        if not math.isfinite(v):
                            raise ValueError("Non-finite override")
                        if min_val <= v <= max_val:
                            return v
                        else:
                            print(f"[glass-policy] Warning: {key}={v} out of bounds [{min_val}, {max_val}], clamping", file=sys.stderr)
                            return max(min_val, min(max_val, v))
                    except ValueError:
                        print(f"[glass-policy] Warning: invalid float for {key}='{val_str}', using {default}", file=sys.stderr)
                        return default
            return default

        def parse_int_override(keys, default, min_val, max_val):
            if isinstance(keys, str):
                keys = [keys]
            for key in keys:
                val_str = policy.get(key, "")
                if val_str:
                    try:
                        v = int(val_str)
                        if min_val <= v <= max_val:
                            return v
                        else:
                            print(f"[glass-policy] Warning: {key}={v} out of bounds [{min_val}, {max_val}], clamping", file=sys.stderr)
                            return max(min_val, min(max_val, v))
                    except ValueError:
                        print(f"[glass-policy] Warning: invalid int for {key}='{val_str}', using {default}", file=sys.stderr)
                        return default
            return default

        bg_val = parse_float_override(["bg_alpha", "alpha_bg"], auto_bg, 0.40, 1.00)
        surface_val = parse_float_override(["surface_alpha", "alpha_surface"], auto_surface, 0.40, 1.00)
        popup_val = parse_float_override(["popup_alpha", "alpha_popup"], auto_popup, 0.70, 1.00)
        blur_size_val = parse_int_override(["blur_size"], auto_blur_size, 1, 10)
        blur_passes_val = parse_int_override(["blur_passes"], auto_blur_passes, 1, 5)

    # 4. Generate glass.env output with both primary semantic tokens and legacy aliases
    lines = [
        "# Generated by theme-update (Wallust Glass Policy)",
        f"# Signal: luminance={lum:.3f}, chroma={chroma:.3f}, mode={mode}",
        f"GLASS_BG_ALPHA={bg_val:.2f}",
        f"GLASS_SURFACE_ALPHA={surface_val:.2f}",
        f"GLASS_POPUP_ALPHA={popup_val:.2f}",
        f"GLASS_ALPHA_SURFACE={surface_val:.2f}",
        f"GLASS_ALPHA_POPUP={popup_val:.2f}",
        f"GLASS_BLUR_SIZE={blur_size_val}",
        f"GLASS_BLUR_PASSES={blur_passes_val}",
        # Calibrated alpha for Electron/Chromium Wayland clients experiencing double-attenuation (1 - alpha)^2
        # Optical transmission parity condition: (1 - alpha_discord)^2 = 1 - bg_alpha => alpha_discord = 1 - sqrt(1 - bg_alpha)
        f"GLASS_DISCORD_ALPHA={1.0 - math.sqrt(max(0.0, 1.0 - bg_val)):.2f}",
        # Spotify cannot draw a transparent background (its window buffer is opaque under XWayland
        # and native Wayland alike), so the compositor fades the whole window, content included.
        # A step above the surface tier keeps cover art and text readable.
        f"GLASS_SPOTIFY_ALPHA={min(1.0, surface_val + 0.05):.2f}",
    ]

    with open(output_path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")

    print(
        f"[glass-policy] mode={mode} lum={lum:.3f} chroma={chroma:.3f} blur={blur_size_val} "
        f"bg={bg_val:.2f} surface={surface_val:.2f} popup={popup_val:.2f}",
        file=sys.stderr
    )

if __name__ == "__main__":
    main()
