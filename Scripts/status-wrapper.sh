#!/usr/bin/env bash
set -u

RUNTIME_DIR="${XDG_RUNTIME_DIR:-/tmp}"
STATE_FILE="$RUNTIME_DIR/i3bar_cycle_state"
USAGE_CFG="$HOME/.config/i3status/usage.conf"
PERCENT_CFG="$HOME/.config/i3status/percent.conf"

child_pid=""
reload_requested=0

stop_child() {
    if [[ -n "$child_pid" ]] && kill -0 "$child_pid" 2>/dev/null; then
        kill -TERM "$child_pid" 2>/dev/null || true
        wait "$child_pid" 2>/dev/null || true
    fi
    child_pid=""
}

current_cfg() {
    local state=0
    [[ -f "$STATE_FILE" ]] && state=$(<"$STATE_FILE")
    if [[ "$state" == "2" ]]; then
        printf '%s\n' "$PERCENT_CFG"
    else
        printf '%s\n' "$USAGE_CFG"
    fi
}

on_signal() {
    reload_requested=1
    [[ -n "$child_pid" ]] && kill -TERM "$child_pid" 2>/dev/null || true
}

cleanup() {
    stop_child
    exit 0
}

trap 'on_signal' USR1 HUP
trap 'cleanup' INT TERM EXIT

# Emit the i3bar JSON header once
printf '{"version":1}\n[\n'

while true; do
    cfg="$(current_cfg)"
    reload_requested=0

    stdbuf -oL i3status -c "$cfg" | stdbuf -oL awk '
        BEGIN { started = 0 }
        NR == 1 && /^\{"version":1\}/ { next }
        NR == 2 && /^\[[[:space:]]*$/ { next }
        {
            if (started == 1 && /^\[/) {
                sub(/^\[/, ",")
            }
            if (/^\[/ || /^,\[/) {
                started = 1
            }
            print
            fflush()
        }
    ' &
    child_pid=$!

    wait "$child_pid" 2>/dev/null || true
    child_pid=""

    if [[ "$reload_requested" -eq 0 ]]; then
        sleep 0.5
    fi
done
