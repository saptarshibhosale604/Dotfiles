#!/usr/bin/env bash
set -u

RUNTIME_DIR="${XDG_RUNTIME_DIR:-/tmp}"
STATE_FILE="$RUNTIME_DIR/i3bar_cycle_state"
USAGE_CFG="$HOME/.config/i3status/usage.conf"
PERCENT_CFG="$HOME/.config/i3status/percent.conf"

# Clickable bar button: left-clicking it runs BUTTON_SCRIPT.
# \uf135 is the Nerd Font rocket icon.
BUTTON_SCRIPT="$HOME/.config/i3/button.sh"
export BUTTON='{"name":"launcher","full_text":" \uf135 "}'

child_pid=""
clicks_pid=""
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

# i3bar writes one JSON line to our stdin for each click
read_clicks() {
    # Mod+b signals every wrapper process, so this one must ignore it
    trap '' USR1 HUP
    local line left_click='"button":1[,}]'
    while IFS= read -r line; do
        if [[ "$line" == *'"name":"launcher"'* && "$line" =~ $left_click ]]; then
            # setsid: hiding the bar must not pause the launched script
            setsid -f bash "$BUTTON_SCRIPT" </dev/null >/dev/null 2>&1 3<&-
        fi
    done
}

cleanup() {
    stop_child
    [[ -n "$clicks_pid" ]] && kill "$clicks_pid" 2>/dev/null
    exit 0
}

trap 'on_signal' USR1 HUP
trap 'cleanup' INT TERM EXIT

# Emit the i3bar JSON header once. The empty first array means every
# later status line can safely start with a comma.
printf '{"version":1,"click_events":true}\n[\n[]\n'

# Background jobs get /dev/null as stdin unless it is passed explicitly
exec 3<&0
read_clicks <&3 &
clicks_pid=$!

while true; do
    reload_requested=0
    cfg="$(current_cfg)"

    # Keep only status arrays (this drops i3status's own header), add the
    # button, and give each array one leading comma, even after a reload.
    # Process substitution makes $! the PID of i3status rather than awk.
    stdbuf -oL i3status -c "$cfg" > >(awk '
        /^,?\[.*\]$/ {
            sub(/^,?\[/, "")
            print ",[" ENVIRON["BUTTON"] "," $0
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
