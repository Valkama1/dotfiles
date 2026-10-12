#!/usr/bin/env bash
# Media key with tap/hold behaviour: a tap changes track, holding seeks.
#
# Usage: media-key.sh <next|prev> <press|release>
#
# Track changes go through Noctalia so its media widget and OSD stay in sync.
# Seeking has no IPC equivalent, so it uses playerctl directly.
set -euo pipefail

action="${1:?usage: media-key.sh <next|prev> <press|release>}"
state="${2:?usage: media-key.sh <next|prev> <press|release>}"

# Per-user, per-boot runtime dir; /tmp is shared and survives logout.
runtime_dir="${XDG_RUNTIME_DIR:-/tmp}/hypr-media-key"
mkdir -p "$runtime_dir"

held_file="$runtime_dir/${action}.held"
time_file="$runtime_dir/${action}.pressed-at"

readonly HOLD_THRESHOLD_MS=400
readonly SEEK_STEP=5
readonly SEEK_INTERVAL=0.1

case "$state" in
press)
    date +%s%3N > "$time_file"
    : > "$held_file"

    # After the threshold, start seeking for as long as the key is down.
    (
        # ms -> seconds without awk: bash arithmetic and the printf builtin.
        printf -v threshold_s '%d.%03d' \
            $(( HOLD_THRESHOLD_MS / 1000 )) $(( HOLD_THRESHOLD_MS % 1000 ))
        sleep "$threshold_s"
        while [[ -e "$held_file" ]]; do
            if [[ "$action" == "next" ]]; then
                playerctl position "${SEEK_STEP}+" 2>/dev/null || true
            else
                playerctl position "${SEEK_STEP}-" 2>/dev/null || true
            fi
            sleep "$SEEK_INTERVAL"
        done
    ) &
    ;;

release)
    rm -f "$held_file"
    [[ -r "$time_file" ]] || exit 0

    pressed_at="$(<"$time_file")"
    rm -f "$time_file"

    # An empty or truncated timestamp would make the arithmetic below a syntax
    # error, and `set -e` would kill the script - so the key would just stop
    # working. Treat an unreadable timestamp as "no tap".
    [[ "$pressed_at" =~ ^[0-9]+$ ]] || exit 0

    held_ms=$(( $(date +%s%3N) - pressed_at ))

    # Short press: it was a tap, so change track rather than seek.
    if (( held_ms < HOLD_THRESHOLD_MS )); then
        if [[ "$action" == "next" ]]; then
            noctalia msg media next
        else
            noctalia msg media previous
        fi
    fi
    ;;

*)
    printf 'unknown state: %s\n' "$state" >&2
    exit 1
    ;;
esac
