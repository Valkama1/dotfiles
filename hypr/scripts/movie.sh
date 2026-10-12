#!/usr/bin/env bash
# Play files with mpv on the TV in the 10-bit "movie" profile.
#
#   movie.sh <mpv args...>
#
# Switches to the movie profile (TV, 10-bit swapchain) if not already there,
# turns on Noctalia Do Not Disturb, runs mpv, then puts both back. The profile
# switch is a modeset: the TV blanks for a few seconds each way.
# ~/.config/mpv/mpv.conf does the HDR passthrough and multichannel audio.
set -u
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
state_dir=${XDG_STATE_HOME:-$HOME/.local/state}/hypr
state_file=$state_dir/monitor-profile
toggle=$here/monitor-toggle.sh

if [ -z "${WAYLAND_DISPLAY:-}" ]; then
  for s in "$XDG_RUNTIME_DIR"/noctalia-wayland-*.sock; do
    [ -S "$s" ] || continue
    s=${s##*/noctalia-}; export WAYLAND_DISPLAY=${s%.sock}; break
  done
fi
noct() { noctalia msg "$@" >/dev/null 2>&1; }

before=$(cat "$state_file" 2>/dev/null || echo gaming)
# Lua config: hyprctl dispatch takes Lua, so "workspace 3" is a syntax error.
focus_ws() { hyprctl dispatch "hl.dsp.focus({ workspace = $1 })" >/dev/null 2>&1; }
ws_before=$(hyprctl activeworkspace -j 2>/dev/null | python3 -c '
import json,sys
d=json.load(sys.stdin); print(d["id"] if d["id"] > 0 else "\"name:%s\"" % d["name"])' 2>/dev/null)
tv_format() { hyprctl monitors -j 2>/dev/null | python3 -c '
import json,sys
for m in json.load(sys.stdin):
    if m["name"] == "HDMI-A-1": print(m["currentFormat"])' 2>/dev/null; }
wait_format() {  # $1 = expected DRM format; up to 25 s
  # currentFormat is the buffer on the display plane: with a game in direct
  # scanout it reads the game's 8-bit, not the swapchain. Keep the empty
  # "movie" workspace focused while measuring so the compositor's own
  # buffer is what is on the plane.
  local i; for i in $(seq 1 25); do
    focus_ws '"name:movie"'
    [ "$(tv_format)" = "$1" ] && return 0; sleep 1
  done; return 1
}

if [ "$before" != movie ]; then
  "$toggle" movie
  # Hyprland tries the 10-bit swapchain once at reload and silently falls
  # back to 8-bit if the HDMI link is mid-resync at that moment. Verify, and
  # reload once more if so. Starting mpv while the link is still settling
  # also hung its Vulkan output once (stuck on a GPU fence), so wait for the
  # format first and then give the TV a few more seconds.
  if ! wait_format XRGB2101010; then
    hyprctl reload >/dev/null 2>&1
    wait_format XRGB2101010 || notify-send -a "Movie" -u critical "10-bit mode did not apply" "Playing at 8-bit. Try SUPER+SHIFT+F10 again."
  fi
  sleep 5
fi
# The mpv-movie window rule (conf/rules.lua) parks mpv on the "movie"
# workspace when the window maps, whatever a reload or the TV's link resync
# did to the active workspace in the meantime.

dnd_was=$(noctalia msg notification-dnd-status 2>/dev/null)
noct notification-dnd-set true

mpv --fs --wayland-app-id=mpv-movie "$@"
rc=$?
[ -n "$ws_before" ] && focus_ws "$ws_before"

[ "$dnd_was" = on ] || noct notification-dnd-set false
case $before in
  movie) ;;                      # was already there, leave it
  gaming) "$toggle" tv ;;        # started from the desk: stay on the couch, 8-bit
  *) "$toggle" "$before" ;;
esac
exit $rc
