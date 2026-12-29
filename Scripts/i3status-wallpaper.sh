#!/usr/bin/env bash

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SELECTOR="${SCRIPT_DIR}/wallpaper-selector.sh"
I3STATUS_CFG="${I3STATUS_CFG:-$HOME/.config/i3status/config}"
LOCK_DIR="${XDG_RUNTIME_DIR:-/tmp}/feh-wallpaper.lock"
LOG_FILE="${XDG_STATE_HOME:-$HOME/.local/state}/wallpaper/toggle.log"
ICON=""

mkdir -p "$(dirname "$LOG_FILE")"

apply_wallpaper() {
  if ! mkdir "$LOCK_DIR" 2>/dev/null; then
    return 0
  fi
  trap 'rmdir "$LOCK_DIR" 2>/dev/null || true' RETURN

  local img
  if img="$("$SELECTOR" 2>>"$LOG_FILE")"; then
    if feh --no-fehbg --bg-fill "$img" >>"$LOG_FILE" 2>&1; then
      printf '%s OK %s\n' "$(date -Is)" "$img" >> "$LOG_FILE"
    else
      printf '%s ERR feh failed for %s\n' "$(date -Is)" "$img" >> "$LOG_FILE"
    fi
  else
    printf '%s ERROR selector failed\n' "$(date -Is)" >> "$LOG_FILE"
  fi
}

# Background listener for i3bar click events on stdin
(
  while IFS= read -r line; do
    clean="${line#,}"
    clean="${clean# }"
    if echo "$clean" | jq -e '
      type == "array" and length > 0 and
      (.[0].name // "") == "wallpaper" and
      (.[0].button // 0) == 1
    ' >/dev/null 2>&1; then
      apply_wallpaper &
    fi
  done
) &
CLICK_PID=$!

cleanup() {
  kill "$CLICK_PID" 2>/dev/null || true
}
trap cleanup EXIT INT TERM

# Start i3status and inject wallpaper button into each array
if [[ -f "$I3STATUS_CFG" ]]; then
  i3status -c "$I3STATUS_CFG"
else
  i3status
fi | while IFS= read -r line; do
  # Strip leading comma and whitespace for JSON parsing
  clean="${line#,}"
  clean="${clean# }"

  if echo "$clean" | jq -e 'type == "object"' >/dev/null 2>&1; then
    # Header object: pass through with click_events
    echo "$clean" | jq -c --arg icon "$ICON" '
      if has("click_events") then . else . + {click_events: true} end
    '
  elif echo "$clean" | jq -e 'type == "array"' >/dev/null 2>&1; then
    # Array of status blocks: inject wallpaper button
    # Preserve leading comma if original line had one
    if [ "$line" != "$clean" ]; then
      echo ",$(echo "$clean" | jq -c --arg icon "$ICON" '
        ([{
          name: "wallpaper",
          instance: "cycle",
          full_text: $icon,
          separator: true,
          separator_block_width: 12
        }] + .)
      ')"
    else
      echo "$clean" | jq -c --arg icon "$ICON" '
        ([{
          name: "wallpaper",
          instance: "cycle",
          full_text: $icon,
          separator: true,
          separator_block_width: 12
        }] + .)
      '
    fi
  else
    # Pass through other lines (like '[') unchanged
    echo "$line"
  fi
done
