#!/bin/bash

OPTIONS="󰹑  Monitor
󰹑  Window
󰹑  Region
󰹑  Monitor (Clipboard)
󰹑  Region (Clipboard)"

CHOICE=$(echo -e "$OPTIONS" | rofi -dmenu -i -p "Hyprshot")

case "$CHOICE" in
    *Monitor)
        hyprshot -m output
        ;;
    *Window)
        hyprshot -m window
        ;;
    *Region)
        hyprshot -m region
        ;;
    *"Monitor (Clipboard)")
        hyprshot -m output --clipboard-only
        ;;
    *"Region (Clipboard)")
        hyprshot -m region --clipboard-only
        ;;
esac