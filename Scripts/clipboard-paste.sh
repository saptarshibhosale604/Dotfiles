#!/bin/sh
export LC_ALL=C.UTF-8
export LANG=C.UTF-8

selected=$(CM_LAUNCHER=/home/ssblinux/Dotfiles/Scripts/clipboard-rofi.sh clipmenu)
if [ -n "$selected" ]; then
    printf "%s" "$selected" | xclip -selection clipboard
fi
