#!/usr/bin/env bash
set -euo pipefail

WALLPAPER_DIR="${WALLPAPER_DIR:-/home/ssblinux/Downloads/Wallpaper}"
STATE_FILE="${WALLPAPER_STATE_FILE:-${XDG_STATE_HOME:-$HOME/.local/state}/wallpaper/last_path}"
THUMB_DIR="${WALLPAPER_THUMB_DIR:-${XDG_CACHE_HOME:-$HOME/.cache}/rofi-wallpaper-thumbs}"
LOCK_DIR="${WALLPAPER_LOCK_DIR:-${XDG_RUNTIME_DIR:-/tmp}/rofi-wallpaper-selector.lock}"
THUMB_SIZE="${WALLPAPER_THUMB_SIZE:-256}"
RANDOM_LABEL="${WALLPAPER_RANDOM_LABEL:-🎲 Random Wallpaper}"

if [[ -n "${FEH_ARGS:-}" ]]; then
  read -r -a FEH_OPTS <<< "$FEH_ARGS"
else
  FEH_OPTS=(--bg-fill)
fi

die_rofi() {
  local msg="$1"
  printf '%s\n' "$msg" >&2
  exit 1
}

command -v feh >/dev/null 2>&1 || die_rofi "ERROR: feh not found in PATH"
[[ -d "$WALLPAPER_DIR" ]] || die_rofi "ERROR: WALLPAPER_DIR not found: $WALLPAPER_DIR"

WALLPAPER_DIR="${WALLPAPER_DIR%/}"
[[ -n "$WALLPAPER_DIR" ]] || WALLPAPER_DIR="/"

mapfile -d '' -t REL_IMAGES < <(
  cd "$WALLPAPER_DIR" && \
  find . -type f \
    \( -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.png' -o -iname '*.webp' \) \
    -print0 | LC_ALL=C sort -z | sed -z 's|^\./||'
)

if (( ${#REL_IMAGES[@]} == 0 )); then
  die_rofi "ERROR: No images found in $WALLPAPER_DIR"
fi

hash_str() {
  if command -v sha256sum >/dev/null 2>&1; then
    printf '%s' "$1" | sha256sum | awk '{print $1}'
  else
    cksum <<< "$1" | awk '{print $1}'
  fi
}

ensure_thumb() {
  local src="$1"
  local key thumb tmp
  key="$(hash_str "${src}:${THUMB_SIZE}")"
  thumb="${THUMB_DIR}/${key}.png"

  if [[ -f "$thumb" && "$thumb" -nt "$src" ]]; then
    printf '%s' "$thumb"
    return 0
  fi

  mkdir -p "$THUMB_DIR"
  tmp="${thumb}.tmp.$$"

  if command -v ffmpeg >/dev/null 2>&1; then
    if ffmpeg -loglevel error -y -i "$src" \
      -vf "scale=${THUMB_SIZE}:${THUMB_SIZE}:force_original_aspect_ratio=decrease" \
      "$tmp" 2>/dev/null; then
      mv -f "$tmp" "$thumb"
      printf '%s' "$thumb"
      return 0
    fi
    rm -f "$tmp"
  fi

  if command -v magick >/dev/null 2>&1; then
    if magick "$src" -thumbnail "${THUMB_SIZE}x${THUMB_SIZE}>" "$tmp" 2>/dev/null; then
      mv -f "$tmp" "$thumb"
      printf '%s' "$thumb"
      return 0
    fi
    rm -f "$tmp"
  elif command -v convert >/dev/null 2>&1; then
    if convert "$src" -thumbnail "${THUMB_SIZE}x${THUMB_SIZE}>" "$tmp" 2>/dev/null; then
      mv -f "$tmp" "$thumb"
      printf '%s' "$thumb"
      return 0
    fi
    rm -f "$tmp"
  fi

  # Fallback if no thumbnailer is available
  printf '%s' "$src"
}

print_menu() {
  # Row 0: Random wallpaper action
  printf '%s\0icon\x1f%s\n' "$RANDOM_LABEL" "roll"

  local rel full thumb
  for rel in "${REL_IMAGES[@]}"; do
    full="${WALLPAPER_DIR}/${rel}"
    thumb="$(ensure_thumb "$full")"
    printf '%s\0icon\x1f%s\n' "$rel" "$thumb"
  done
}

RETV="${ROFI_RETV:-0}"
SELECTION="${1-}"

# Rofi script-mode protocol:
#   RETV=0, no $1   -> initial call: print menu
#   RETV=0, $1 set  -> user made selection: apply wallpaper
#   RETV=1          -> user cancelled: exit cleanly
#   RETV=10         -> toggle/re-query: print menu
if [[ -z "$SELECTION" ]]; then
  # No selection made: print menu (covers RETV=0, RETV=10, and any other non-cancel)
  print_menu
  exit 0
fi

#if (( RETV == 1 )); then
  ## User cancelled
  #exit 0
#fi

acquire_lock() {
  local tries=0
  until mkdir "$LOCK_DIR" 2>/dev/null; do
    tries=$((tries + 1))
    if (( tries > 100 )); then
      die_rofi "ERROR: Timed out waiting for lock: $LOCK_DIR"
    fi
    sleep 0.05
  done
  trap 'rmdir "$LOCK_DIR" 2>/dev/null || true' EXIT
}

acquire_lock

LAST_PATH=""
if [[ -f "$STATE_FILE" ]]; then
  LAST_PATH="$(<"$STATE_FILE")"
fi

if [[ "$SELECTION" == "$RANDOM_LABEL" ]]; then
  CANDIDATES=()
  for rel in "${REL_IMAGES[@]}"; do
    full="${WALLPAPER_DIR}/${rel}"
    if (( ${#REL_IMAGES[@]} > 1 )) && [[ "$full" == "$LAST_PATH" ]]; then
      continue
    fi
    CANDIDATES+=("$full")
  done
  if (( ${#CANDIDATES[@]} == 0 )); then
    CANDIDATES=("${REL_IMAGES[@]/#/${WALLPAPER_DIR}/}")
  fi
  IDX=$(( RANDOM % ${#CANDIDATES[@]} ))
  FULL_PATH="${CANDIDATES[$IDX]}"
else
  MATCHED=""
  for rel in "${REL_IMAGES[@]}"; do
    if [[ "$rel" == "$SELECTION" ]]; then
      MATCHED="$rel"
      break
    fi
  done
  [[ -n "$MATCHED" ]] || die_rofi "ERROR: Invalid selection: $SELECTION"
  FULL_PATH="${WALLPAPER_DIR}/${MATCHED}"
  [[ -f "$FULL_PATH" ]] || die_rofi "ERROR: File missing: $FULL_PATH"
fi

feh "${FEH_OPTS[@]}" "$FULL_PATH"

mkdir -p "$(dirname "$STATE_FILE")"
TMP_STATE="${STATE_FILE}.tmp.$$"
printf '%s' "$FULL_PATH" > "$TMP_STATE"
mv -f "$TMP_STATE" "$STATE_FILE"

exit 0
