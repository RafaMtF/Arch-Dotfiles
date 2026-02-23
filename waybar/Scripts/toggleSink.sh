#!/bin/bash
# Toggle between source 40 and 41
CURRENT=$(wpctl status | grep -A 1 "Sinks" | grep "*" | awk '{print $3}')

# echo "$CURRENT"

if [ "$CURRENT" == "53." ]; then
    wpctl set-default 55
else
    wpctl set-default 53
fi