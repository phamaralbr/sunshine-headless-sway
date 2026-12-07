#!/bin/bash
# Keeps Sunshine's capture stream on the Sunshine sink's monitor.
#
# When restore-default-sink.sh switches the system default sink back to
# the host DAC, unpinned capture streams can follow the default switch
# and capture desktop audio into the Moonlight stream. This script
# locates Sunshine's source-output and pins it to sink-sunshine-stereo.monitor.

TARGET_SOURCE="sink-sunshine-stereo.monitor"

pin_capture() {
    local target_idx
    target_idx=$(pactl list short sources 2>/dev/null | awk -v s="$TARGET_SOURCE" '$2 == s {print $1; exit}')
    [ -n "$target_idx" ] || return 0

    pactl list source-outputs 2>/dev/null | awk -v tidx="$target_idx" '
        /^Source Output #/ { id = substr($3, 2); src = ""; app = "" }
        /^[[:space:]]*Source: / { src = $2 }
        /application\.name = "sunshine"/ { app = 1 }
        app && id != "" && src != tidx { print id; app = ""; id = "" }
    ' | while read -r id; do
        pactl move-source-output "$id" "$TARGET_SOURCE" 2>/dev/null
    done
}

# Initial pass in case Sunshine's capture stream is already active or starting up
for _ in 1 2 3; do
    pin_capture
    sleep 1
done

# React to new/changed source-output or default-sink events without polling
pactl subscribe 2>/dev/null | grep --line-buffered -E "Event '(new|change)' on (source-output|server)" | while read -r _; do
    pin_capture
done

