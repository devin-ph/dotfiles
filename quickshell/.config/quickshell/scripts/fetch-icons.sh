#!/usr/bin/env bash
# Fetches the Phosphor icons the shell uses (https://phosphoricons.com, MIT licence) into
# icons/phosphor/{regular,bold,fill}/<name>.svg. Add a name here, then run it again.
set -euo pipefail
VERSION=2.1.1
BASE="https://cdn.jsdelivr.net/npm/@phosphor-icons/core@$VERSION/assets"
DEST="$(cd "$(dirname "$0")/.." && pwd)/icons/phosphor"
NAMES=(
  speaker-high speaker-low speaker-none speaker-slash microphone microphone-slash
  bell bell-slash wifi-high wifi-medium wifi-low wifi-none wifi-slash wifi-x network
  bluetooth bluetooth-slash bluetooth-connected battery-full battery-high battery-medium battery-low battery-empty
  battery-charging battery-plus battery-warning heart plug power arrow-clockwise sign-out lock
  magnifying-glass sun sun-dim sun-horizon arrow-left arrows-left-right laptop speaker-hifi play pause skip-back skip-forward music-note x caret-left caret-right caret-up
  caret-down warning headphones headset keyboard mouse device-mobile desktop
  moon cpu monitor memory hard-drives leaf scales gauge shuffle repeat repeat-once
  selection app-window paint-brush crop eyedropper arrow-counter-clockwise copy floppy-disk text-t push-pin palette camera drop-half circle arrows-out-simple
  trash globe clipboard-text image video-camera stop check eye eye-slash
  timer translate arrow-up-right hand-pointing hand-tap arrows-vertical arrows-down-up trend-up
)
for weight in regular bold fill; do
  mkdir -p "$DEST/$weight"
  for name in "${NAMES[@]}"; do
    file="$name.svg"; [ "$weight" = regular ] || file="$name-$weight.svg"
    curl -fsSL "$BASE/$weight/$file" -o "$DEST/$weight/$name.svg" || { echo "missing: $weight/$name" >&2; exit 1; }
  done
done
curl -fsSL "https://cdn.jsdelivr.net/npm/@phosphor-icons/core@$VERSION/LICENSE" -o "$DEST/LICENSE"
echo "fetched ${#NAMES[@]} icons × 3 weights into $DEST"
