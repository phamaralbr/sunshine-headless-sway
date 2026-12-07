#!/bin/bash
# Restores the host's default audio sink after Sunshine changes it.
# Sunshine sets audio_sink as the system default when a client connects.
# Uses systemd-run to spawn a detached watcher that survives prep-cmd cleanup.

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
STATE_FILE="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}/sunshine-host-default-sink"
SUNSHINE_SINK="sink-sunshine-stereo"

# Determine the host's physical default sink (never record sink-sunshine-stereo)
HOST_SINK=$(pactl get-default-sink 2>/dev/null)
if [ -n "$HOST_SINK" ] && [ "$HOST_SINK" != "$SUNSHINE_SINK" ]; then
    printf '%s\n' "$HOST_SINK" > "$STATE_FILE"
elif [ -f "$STATE_FILE" ]; then
    HOST_SINK=$(cat "$STATE_FILE" 2>/dev/null)
else
    HOST_SINK=$(pactl list short sinks 2>/dev/null | awk -v s="$SUNSHINE_SINK" '$2 != s {print $2; exit}')
fi

if [ -z "$HOST_SINK" ] || [ "$HOST_SINK" = "$SUNSHINE_SINK" ]; then
    exit 0
fi

# Clean up any previous instance
systemctl --user stop sunshine-sink-restore 2>/dev/null
systemctl --user reset-failed sunshine-sink-restore 2>/dev/null

# Launch a detached watcher via systemd-run (survives prep-cmd cleanup)
systemd-run --user --no-block --unit=sunshine-sink-restore \
    bash -c '
        HOST_SINK="$1"
        for _ in $(seq 1 30); do
            sleep 1
            CUR=$(pactl get-default-sink 2>/dev/null)
            if [ -n "$CUR" ] && [ "$CUR" != "$HOST_SINK" ]; then
                pactl set-default-sink "$HOST_SINK" 2>/dev/null
                exit 0
            fi
        done
    ' _ "$HOST_SINK"

# Keep Sunshine's capture on its own sink's monitor
systemctl --user stop sunshine-capture-fix 2>/dev/null
systemctl --user reset-failed sunshine-capture-fix 2>/dev/null
FIX_CAPTURE="$SCRIPT_DIR/fix-capture.sh"
if [ ! -f "$FIX_CAPTURE" ]; then
    FIX_CAPTURE="$HOME/.config/sway-sunshine/fix-capture.sh"
fi
systemd-run --user --no-block --unit=sunshine-capture-fix "$FIX_CAPTURE"
