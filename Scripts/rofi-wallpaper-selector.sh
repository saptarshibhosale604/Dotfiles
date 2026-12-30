#!/usr/bin/env bash
set -euo pipefail

# --- Configuration ---
WALLPAPER_DIR="${WALLPAPER_DIR:-/home/ssblinux/Downloads/Wallpaper}"
STATE_FILE="${WALLPAPER_STATE_FILE:-${XDG_STATE_HOME:-$HOME/.local/state}/wallpaper/last_path}"
FEH_ARGS=(--bg-fill)

# --- Pre-flight checks ---
if ! command -v feh >/dev/null 2>&1; then
  echo "ERROR: feh is not installed or not in PATH" >&2
  exit 1
fi

if [[ ! -d "$WALLPAPER_DIR" ]]; then
  echo "ERROR: WALLPAPER_DIR not found: $WALLPAPER_DIR" >&2
  exit 1
fi

# --- Build wallpaper index: relative path -> full path ---
declare -A WALLPAPER_MAP
RELATIVE_PATHS=()

while IFS= read -r -d '' full_path; do
  rel_path="${full_path#$WALLPAPER_DIR/}"
  WALLPAPER_MAP["$rel_path"]="$full_path"
  RELATIVE_PATHS+=("$rel_path")
done < <(find "$WALLPAPER_DIR" -type f \
  \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) \
  -print0 | sort -z)

if (( ${#RELATIVE_PATHS[@]} == 0 )); then
  echo "ERROR: No images found in $WALLPAPER_DIR" >&2
  exit 1
fi

# --- Rofi script-mode protocol ---
# Call 1 (no arguments): emit candidate list to stdout
if [[ $# -eq 0 ]]; then
  for rel in "${RELATIVE_PATHS[@]}"; do
    printf '%s\n' "$rel"
  done
  exit 0
fi

# Call 2 ($1 = selected relative path): apply wallpaper
SELECTED_REL="$1"
FULL_PATH="${WALLPAPER_MAP[$SELECTED_REL]:-}"

if [[ -z "$FULL_PATH" ]]; then
  echo "ERROR: Selected wallpaper not found in index: $SELECTED_REL" >&2
  exit 1
fi

# Apply wallpaper
if feh "${FEH_ARGS[@]}" "$FULL_PATH"; then
  mkdir -p "$(dirname "$STATE_FILE")"
  printf '%s' "$FULL_PATH" > "$STATE_FILE"
  # Exit 0 signals Rofi to close cleanly after selection
  exit 0
else
  echo "ERROR: feh failed to apply $FULL_PATH" >&2
  exit 1
fi
