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

# Emit the i3bar JSON header once. The empty first array means every
# later status line can safely start with a comma.
printf '{"version":1}\n[\n[]\n'

while true; do
    reload_requested=0
    cfg="$(current_cfg)"

    # Keep only status arrays (this drops i3status's own header) and give
    # each one exactly one leading comma, including the first after a reload.
    # Process substitution makes $! the PID of i3status rather than awk.
    stdbuf -oL i3status -c "$cfg" > >(awk '
        /^,?\[.*\]$/ {
            sub(/^,/, "")
            print "," $0
            fflush()
        }
    ') &
    child_pid=$!

    wait "$child_pid" 2>/dev/null || true
    child_pid=""

    if [[ "$reload_requested" -eq 0 ]]; then
        sleep 0.5
    fi
done
