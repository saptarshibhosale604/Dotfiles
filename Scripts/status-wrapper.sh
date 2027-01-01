#!/usr/bin/env bash
set -u

###############################################################################
# status-wrapper.sh — i3bar status dispatcher with focused window title
#
# Chains i3status output into i3bar JSON protocol, injects a clickable
# launcher button, cycles between usage/percent i3status configs, and
# prepends the focused window title to every status array line.
###############################################################################

# Toggle focused window title in the bar: 1 = show, 0 = hide
SHOW_WINDOW_TITLE=1

RUNTIME_DIR="${XDG_RUNTIME_DIR:-/tmp}"
STATE_FILE="$RUNTIME_DIR/i3bar_cycle_state"
TITLE_FILE="$RUNTIME_DIR/i3bar_title"
USAGE_CFG="$HOME/.config/i3status/usage.conf"
PERCENT_CFG="$HOME/.config/i3status/percent.conf"
I3STATUS_CONFIG="$HOME/.config/i3status/config"

# Clickable bar button: left-clicking it runs BUTTON_SCRIPT.
# \uf135 is the Nerd Font rocket icon.
BUTTON_SCRIPT="$HOME/.config/i3/button.sh"
export BUTTON='{"name":"launcher","full_text":" \uf135 "}'

MAX_TITLE_LEN=60

child_pid=""
clicks_pid=""
title_watcher_pid=""
reload_requested=0

###############################################################################
# Title helpers
###############################################################################

json_escape() {
    # JSON-escape a string: backslash, double-quote, and control chars.
    local s="$1"
    s="${s//\\/\\\\}"
    s="${s//\"/\\\"}"
    s="${s//$'\n'/\\n}"
    s="${s//$'\r'/\\r}"
    s="${s//$'\t'/\\t}"
    printf '%s' "$s"
}

truncate_title() {
    local title="$1"
    if [[ -z "$title" ]]; then
        printf ''
        return
    fi
    if [[ ${#title} -le $MAX_TITLE_LEN ]]; then
        printf '%s' "$title"
    else
        printf '%s…' "${title:0:$((MAX_TITLE_LEN - 1))}"
    fi
}

get_focused_title() {
    # Return the focused window title, or empty string if none.
    local tree title
    tree=$(i3-msg -t get_tree 2>/dev/null) || return
    title=$(printf '%s' "$tree" | python3 -c '
import sys, json
try:
    data = json.load(sys.stdin)
except Exception:
    sys.exit(0)

def find_focused(node):
    if not isinstance(node, dict):
        return None
    if node.get("focused"):
        return node.get("name", "") or ""
    for child in node.get("nodes", []) or []:
        found = find_focused(child)
        if found is not None:
            return found
    for child in node.get("floating_nodes", []) or []:
        found = find_focused(child)
        if found is not None:
            return found
    return None

t = find_focused(data)
if t:
    print(t, end="")
') || return
    printf '%s' "$title"
}

write_title() {
    local tmp_file="${TITLE_FILE}.tmp"
    if [[ "${SHOW_WINDOW_TITLE:-1}" != "1" ]]; then
        : > "$tmp_file"
        mv -f "$tmp_file" "$TITLE_FILE"
        return
    fi

    local title truncated escaped
    title=$(get_focused_title)
    truncated=$(truncate_title "$title")
    if [[ -n "$truncated" ]]; then
        escaped=$(json_escape "$truncated")
        printf '{"name": "title", "full_text": "%s", "color": "#ffffff"}' "$escaped" > "$tmp_file"
    else
        : > "$tmp_file"
    fi
    mv -f "$tmp_file" "$TITLE_FILE"
}

title_watcher() {
    write_title
    if [[ "${SHOW_WINDOW_TITLE:-1}" != "1" ]]; then
        # Stay idle until signaled/killed so we don't query i3 when disabled
        while true; do
            sleep 3600
        done
    fi

    # Subscribe to i3 window focus/title events; fall back to polling if it exits.
    i3-msg -t subscribe -m '["window"]' 2>/dev/null | while IFS= read -r _; do
        write_title
    done
    while true; do
        write_title
        sleep 0.5
    done
}

###############################################################################
# Lifecycle
###############################################################################

stop_child() {
    if [[ -n "$child_pid" ]] && kill -0 "$child_pid" 2>/dev/null; then
        kill -TERM "$child_pid" 2>/dev/null || true
        wait "$child_pid" 2>/dev/null || true
    fi
    child_pid=""
}

stop_title_watcher() {
    if [[ -n "$title_watcher_pid" ]] && kill -0 "$title_watcher_pid" 2>/dev/null; then
        kill -TERM "$title_watcher_pid" 2>/dev/null || true
        wait "$title_watcher_pid" 2>/dev/null || true
    fi
    title_watcher_pid=""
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
    stop_title_watcher
    [[ -n "$clicks_pid" ]] && kill "$clicks_pid" 2>/dev/null
    exit 0
}

trap 'on_signal' USR1 HUP
trap 'cleanup' INT TERM EXIT

###############################################################################
# Main
###############################################################################

# Emit the i3bar JSON header once. The empty first array means every
# later status line can safely start with a comma.
printf '{"version":1,"click_events":true}\n[\n[]\n'

# Start title watcher in background
title_watcher &
title_watcher_pid=$!

# Background jobs get /dev/null as stdin unless it is passed explicitly
exec 3<&0
read_clicks <&3 &
clicks_pid=$!

while true; do
    reload_requested=0
    cfg="$(current_cfg)"

    # Write initial title before first i3status tick
    write_title

    # Keep only status arrays (this drops i3status's own header), add the
    # button and title block, and give each array one leading comma,
    # even after a reload.
    stdbuf -oL i3status -c "$cfg" > >(awk -v show_title="$SHOW_WINDOW_TITLE" '
        /^,?\[.*\]$/ {
            sub(/^,?\[/, "")
            title_block = ""
            if (show_title == "1") {
                if ((getline line < "'"$TITLE_FILE"'") > 0) {
                    if (line != "") {
                        title_block = line ","
                    }
                }
                close("'"$TITLE_FILE"'")
            }
            print ",[" ENVIRON["BUTTON"] "," title_block $0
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
