#!/usr/bin/env bash
set -euo pipefail

RUNTIME_DIR="${XDG_RUNTIME_DIR:-/tmp}"
STATE_FILE="$RUNTIME_DIR/i3bar_cycle_state"
USAGE_CFG="$HOME/.config/i3status/usage.conf"
PERCENT_CFG="$HOME/.config/i3status/percent.conf"
ACTIVE_CFG="$HOME/.config/i3status/config"

state=0
if [[ -f "$STATE_FILE" ]]; then
    state=$(<"$STATE_FILE")
fi

case "${1:-next}" in
    init)
        state=0
        printf '%s\n' "$state" > "$STATE_FILE"
        ln -sf "$USAGE_CFG" "$ACTIVE_CFG"
        i3-msg -q "bar mode invisible"
        ;;
    next)
        state=$(( (state + 1) % 3 ))
        # Save before signalling: the wrapper reads this file to pick a config
        printf '%s\n' "$state" > "$STATE_FILE"
        case "$state" in
            0)
                # Hidden
                i3-msg -q "bar mode invisible"
                ;;
            1)
                # Visible: used / total
                ln -sf "$USAGE_CFG" "$ACTIVE_CFG"
                pkill -USR1 -f "status-wrapper.sh" || true
                i3-msg -q "bar mode dock"
                ;;
            2)
                # Visible: percentages
                ln -sf "$PERCENT_CFG" "$ACTIVE_CFG"
                pkill -USR1 -f "status-wrapper.sh" || true
                i3-msg -q "bar mode dock"
                ;;
        esac
        ;;
esac
