#!/usr/bin/env bash
# Switch the desktop's monitor profile, and route audio to match.
#
#   monitor-toggle.sh            toggle: gaming <-> tv
#   monitor-toggle.sh <profile>  jump straight to that profile
#
# Profiles are declared in ~/.config/hypr/hosts/<hostname>.lua. This script
# only persists the choice and reloads; lib/monitors.lua does the applying, so
# monitor specs are never duplicated here.
#
# Audio: profiles that light the TV (HDMI-A-1, via the Marantz AVR) make the AVR
# the default sink (5.1); the desk profile gets the iBasso DAC back. Only the
# DEFAULT SINK is switched here -- the GPU's HDMI card is pinned permanently to
# the AVR's profile (see ~/.config/wireplumber/wireplumber.conf.d/50-gpu-hdmi-avr.conf
# and the gpu-hdmi-avr-profile user service), because changing card profiles at
# runtime raced WirePlumber and wedged PipeWire. If the receiver is asleep (no
# valid ELD on its pin) audio stays on the desk and you get told.
set -euo pipefail

state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/hypr"
state_file="$state_dir/monitor-profile"
mkdir -p "$state_dir"

CYCLE=(gaming tv)
DESK_SINK="alsa_output.usb-ibasso_iBasso-DC04-Pro-01.analog-stereo"
GPU_PCI="0000:03:00.1"                       # RX 9070 HDMI audio function
AVR_SINK="alsa_output.pci-0000_03_00.1.hdmi-surround-extra2"   # pinned; pin 2 = HDMI-A-1
AVR_MATCH="marantz"                          # case-insensitive match on the ELD monitor name

current="gaming"
[[ -r "$state_file" ]] && current="$(<"$state_file")"

if [[ $# -ge 1 ]]; then
    next="$1"
else
    next="${CYCLE[0]}"
    for i in "${!CYCLE[@]}"; do
        if [[ "${CYCLE[$i]}" == "$current" ]]; then
            next="${CYCLE[$(( (i + 1) % ${#CYCLE[@]} ))]}"
            break
        fi
    done
fi

printf '%s\n' "$next" > "$state_file"
hyprctl reload
# This Hyprland build takes Lua dispatchers; plain "dpms on" errors (and must not abort the audio step).
hyprctl dispatch 'hl.dsp.dpms("on")' >/dev/null 2>&1 || true

# Safety net: pull any workspace still parked on a disabled output onto a lit one
# (lib/monitors.lua enables before disabling, but a slow modeset can still race).
rescue_workspaces() {
    local target ws
    target="$(hyprctl -j monitors | jq -r 'first(.[] | select(.focused)) .name // empty')"
    [[ -n "$target" ]] || target="$(hyprctl -j monitors | jq -r '.[0].name // empty')"
    [[ -n "$target" ]] || return 0
    hyprctl -j workspaces | jq -r --argjson lit "$(hyprctl -j monitors | jq '[.[].name]')" \
        '.[] | select(.id > 0 and (.monitor as $m | $lit | index($m) | not)) | .id' |
    while read -r ws; do
        hyprctl dispatch "hl.dsp.workspace.move({ workspace = $ws, monitor = \"$target\" })" >/dev/null
    done
}
sleep 0.5
rescue_workspaces || true

# Noctalia only knows outputs that are enabled, so a wallpaper picked under "ALL"
# never reaches the monitors that were off at the time; they come back with their
# stale per-output entry. Re-apply the default (= last "ALL" pick) once Noctalia
# has registered the newly lit outputs.
sync_wallpaper() {
    local wp out
    wp="$(noctalia msg wallpaper-get 2>/dev/null)" || return 0
    [[ -n "$wp" && "$wp" != error* ]] || return 0
    for _ in $(seq 1 20); do
        out=1
        while read -r mon; do
            noctalia msg wallpaper-get "$mon" 2>/dev/null | grep -q '^error' && out=0
        done < <(hyprctl -j monitors | jq -r '.[].name')
        [[ $out == 1 ]] && break
        sleep 0.25
    done
    noctalia msg wallpaper-set "$wp" >/dev/null 2>&1
}
sync_wallpaper || true

# ---------------------------------------------------------------- audio -----
# Nothing here may abort the script or strand the default sink.
set +e

move_all_streams() {  # follow the new default with whatever is already playing
    pactl list short sink-inputs 2>/dev/null | awk '{print $1}' | while read -r id; do
        pactl move-sink-input "$id" "$1" 2>/dev/null || true
    done
}

avr_awake() {  # a valid ELD naming the AVR on any HDMI pin of the GPU; waits for the link
    local idx c f
    for c in /sys/class/sound/card*; do
        [[ "$(readlink -f "$c/device")" == *"$GPU_PCI"* ]] && idx="$(basename "$c" | tr -dc '0-9')"
    done
    [[ -n "${idx:-}" ]] || return 1
    local tries=16; [[ "${AVR_WAIT:-}" == 1 ]] && tries=1
    for _ in $(seq 1 "$tries"); do
        for f in /proc/asound/card"$idx"/eld#*; do
            grep -qs '^monitor_present[[:space:]]*1' "$f" && grep -qis "^monitor_name.*$AVR_MATCH" "$f" && return 0
        done
        [[ "$tries" -gt 1 ]] && sleep 0.5
    done
    return 1
}

set_default() {  # set + verify + move streams; returns 1 if it didn't take
    timeout 5 pactl set-default-sink "$1" 2>/dev/null
    [[ "$(timeout 5 pactl get-default-sink 2>/dev/null)" == "$1" ]] || return 1
    move_all_streams "$1"
}

audio_to_desk() { set_default "$DESK_SINK"; }

stop_follow() { [[ -r "$state_dir/avr-follow.pid" ]] && { kill "$(<"$state_dir/avr-follow.pid")" 2>/dev/null; rm -f "$state_dir/avr-follow.pid"; }; return 0; }

# Keep audio on the receiver whenever it is actually up, for a bounded time after a
# switch (bounded so this never becomes a daemon). Covers both "AVR already on" and
# "press SUPER+F10 first, then grab the AVR remote". Stops as soon as the profile
# leaves tv. A receiver in standby blips its HDMI link for a few seconds on every
# hotplug; WirePlumber then falls back to the iBasso (51-fallback-sinks.conf) and this
# loop simply re-routes when the link is really up.
avr_follow() {
    local pidf="$state_dir/avr-follow.pid"
    [[ -r "$pidf" ]] && kill "$(<"$pidf")" 2>/dev/null
    (
        echo $BASHPID > "$pidf"
        local announced=0
        for _ in $(seq 1 600); do
            case "$(<"$state_file")" in tv) ;; *) break ;; esac
            if AVR_WAIT=1 avr_awake && timeout 5 pactl list short sinks 2>/dev/null | grep -q "$AVR_SINK" \
               && [[ "$(timeout 5 pactl get-default-sink 2>/dev/null)" != "$AVR_SINK" ]]; then
                if set_default "$AVR_SINK" && [[ $announced == 0 ]]; then
                    notify-send -a "Monitors" "Audio → Marantz" "Receiver detected."; announced=1
                fi
            fi
            sleep 1
        done
        rm -f "$pidf"
    ) >/dev/null 2>&1 &
    disown
}

audio_to_avr() {
    if ! timeout 5 pactl list short sinks 2>/dev/null | grep -q "$AVR_SINK"; then
        audio_to_desk
        notify-send -a "Monitors" -u critical "Audio stayed on the desk" "AVR sink missing — check ~/.config/wireplumber/wireplumber.conf.d/50-gpu-hdmi-avr.conf (journalctl --user -u wireplumber)."
        return 0
    fi
    if avr_awake && set_default "$AVR_SINK"; then
        :   # receiver is up: routed now
    else
        audio_to_desk
        notify-send -a "Monitors" "Audio stays on the desk for now" "Marantz not detected — turn the receiver on and audio follows automatically (for the next 10 min)."
    fi
    avr_follow
}

case "$next" in
    tv)       audio_to_avr ;;
    *)        stop_follow; audio_to_desk ;;
esac
set -e

# --------------------------------------------------------------- notify -----
case "$next" in
    gaming) notify-send -a "Monitors" "Desk setup"      "DP-2 + HDMI-A-2. Audio: iBasso." ;;
    tv)     notify-send -a "Monitors" "Couch setup"     "TV only. Audio: Marantz." ;;
    *)      notify-send -a "Monitors" "Profile: $next" ;;
esac
