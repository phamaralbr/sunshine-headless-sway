#!/bin/bash
# Cleanly shuts down Heroic, Wine/Proton games, and dangling windows

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
SWAYSOCK="${SWAYSOCK:-/run/user/$(id -u)/sway-sunshine.sock}"
export SWAYSOCK

# 1. Ask Heroic and headless Wine processes to close gently
pkill -TERM -x heroic 2>/dev/null
for pid in $(pgrep -f "wineserver" 2>/dev/null); do
    if tr '\0' '\n' < "/proc/$pid/environ" 2>/dev/null | grep -qE '^(PULSE_SINK=sink-sunshine-stereo|SWAYSOCK=.*sway-sunshine\.sock)$'; then
        kill -TERM "$pid" 2>/dev/null
    fi
done

# Wait up to 5 seconds for clean exit
for _ in $(seq 1 5); do
    pgrep -x heroic > /dev/null 2>&1 || break
    sleep 1
done

# 2. Clean up any stuck windows in Sway
if [ -S "$SWAYSOCK" ]; then
    swaymsg '[app_id=".*"] kill' 2>/dev/null || true
    swaymsg '[class=".*"] kill' 2>/dev/null || true
fi

# 3. Reset headless display back to default 1080p60
if [ -x "$SCRIPT_DIR/reset-resolution.sh" ]; then
    "$SCRIPT_DIR/reset-resolution.sh"
fi

