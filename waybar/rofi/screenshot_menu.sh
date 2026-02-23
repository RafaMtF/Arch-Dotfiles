#!/bin/bash

OPTIONS="󰹑  Monitor
󰹑  Window
󰹑  Region
󰹑  Monitor (Clipboard)
󰹑  Region (Clipboard)"

CHOICE=$(echo -e "$OPTIONS" | rofi -dmenu -i -p "Hyprshot")

case "$CHOICE" in
    *Monitor)
        hyprshot -m output -o ~/Pictures/Screenshots
        ;;
    *Window)
        hyprshot -m window -o ~/Pictures/Screenshots
        ;;
    *Region)
        hyprshot -m region -o ~/Pictures/Screenshots
        ;;
    *"Monitor (Clipboard)")
        hyprshot -m output --clipboard-only
        ;;
    *"Region (Clipboard)")
        hyprshot -m region --clipboard-only
        ;;
esac