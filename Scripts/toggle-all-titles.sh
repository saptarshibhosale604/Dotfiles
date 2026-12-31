#!/usr/bin/env bash
set -euo pipefail

state_file="${XDG_RUNTIME_DIR:-/tmp}/i3-titles-hidden"

if [[ -f "$state_file" ]]; then
    i3-msg -q '[all] border normal'
    rm -f "$state_file"
else
    i3-msg -q '[all] border pixel 2'
    touch "$state_file"
fi
