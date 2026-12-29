#!/usr/bin/env bash
set -euo pipefail

WALLPAPER_DIR="${WALLPAPER_DIR:-/home/ssblinux/Downloads/Wallpaper}"
STATE_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/wallpaper/last_path"

if [[ ! -d "$WALLPAPER_DIR" ]]; then
  echo "WALLPAPER_DIR_NOT_FOUND: $WALLPAPER_DIR" >&2
  exit 1
fi

mapfile -d '' -t IMAGES < <(
  find "$WALLPAPER_DIR" -type f \
    \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) \
    -print0
)

if (( ${#IMAGES[@]} == 0 )); then
  echo "NO_IMAGES_FOUND: $WALLPAPER_DIR" >&2
  exit 1
fi

LAST_IMAGE=""
if [[ -f "$STATE_FILE" ]]; then
  LAST_IMAGE="$(<"$STATE_FILE")"
fi

# Pick a random image; avoid repeating the immediate previous one when >1 exists
SELECTED=""
if (( ${#IMAGES[@]} == 1 )); then
  SELECTED="${IMAGES[0]}"
else
  for _ in 1 2 3 4 5; do
    CANDIDATE="${IMAGES[RANDOM % ${#IMAGES[@]}]}"
    if [[ "$CANDIDATE" != "$LAST_IMAGE" ]]; then
      SELECTED="$CANDIDATE"
      break
    fi
  done
  SELECTED="${SELECTED:-${IMAGES[0]}}"
fi

mkdir -p "$(dirname "$STATE_FILE")"
printf '%s' "$SELECTED" > "$STATE_FILE"
printf '%s\n' "$SELECTED"
