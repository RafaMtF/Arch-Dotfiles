
#!/usr/bin/env bash

SINK1="alsa_output.usb-MV-SILICON_fifine_SC3_20190808-00.analog-stereo"
SINK2="alsa_output.pci-0000_09_00.1.hdmi-stereo"

STATUS=$(wpctl status -n)

get_sink_id() {
    awk -v name="$1" '
        /Sinks:/ { found=1; next }
        /Sources:/ { found=0 }
        found && index($0, name) {
            for (i=1; i<=NF; i++) {
                if ($i ~ /^[0-9]+\.$/) {
                    sub(/\.$/, "", $i)
                    print $i
                    exit
                }
            }
        }
    ' <<< "$STATUS"
}

ID1=$(get_sink_id "$SINK1")
ID2=$(get_sink_id "$SINK2")

if [[ -z "$ID1" || -z "$ID2" ]]; then
    notify-send "Audio Toggle" "Could not find both audio devices."
    exit 1
fi

CURRENT=$(awk '
    /Sinks:/ { found=1; next }
    /Sources:/ { found=0 }
    found && /\*/ {
        for (i=1; i<=NF; i++) {
            if ($i ~ /^[0-9]+\.$/) {
                sub(/\.$/, "", $i)
                print $i
                exit
            }
        }
    }
' <<< "$STATUS")

if [[ "$CURRENT" == "$ID1" ]]; then
    wpctl set-default "$ID2"
else
    wpctl set-default "$ID1"
fi
