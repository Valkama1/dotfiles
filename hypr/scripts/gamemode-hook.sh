#!/usr/bin/env bash
# gamemode [custom] start/end hook. Runs from gamemoded.service, which has
# XDG_RUNTIME_DIR but no WAYLAND_DISPLAY or HYPRLAND_INSTANCE_SIGNATURE, so
# both the compositor and the shell have to be found by hand.
#
#   start: strip blur/shadows/animations, dismiss open notifications and
#          turn on Noctalia Do Not Disturb. A notification popup over a
#          fullscreen game knocks Hyprland out of direct scanout, which
#          shows as a full-screen flash on the TV.
#   end:   restore the decorations; restore DND to what it was before.
set -u
mode=${1:-}
state_dir=${XDG_STATE_HOME:-$HOME/.local/state}/hypr
dnd_file=$state_dir/gamemode-dnd-was
mkdir -p "$state_dir"

# Noctalia's IPC socket is named after the Wayland display it runs on.
if [ -z "${WAYLAND_DISPLAY:-}" ]; then
  for s in "$XDG_RUNTIME_DIR"/noctalia-wayland-*.sock; do
    [ -S "$s" ] || continue
    s=${s##*/noctalia-}; export WAYLAND_DISPLAY=${s%.sock}; break
  done
fi

# The Lua config parser rejects `hyprctl keyword`; `eval` with hl.config works.
hypr() { hyprctl --instance 0 eval "hl.config({ $1 })" >/dev/null 2>&1; }
noct() { noctalia msg "$@" 2>/dev/null; }

case $mode in
  start)
    hypr "decoration = { blur = { enabled = false }, shadow = { enabled = false } }, animations = { enabled = false }"
    noct notification-dnd-status > "$dnd_file"   # "on" / "off"
    noct notification-clear-active
    noct notification-dnd-set true
    ;;
  end)
    hypr "decoration = { blur = { enabled = true }, shadow = { enabled = true } }, animations = { enabled = true }"
    if [ "$(cat "$dnd_file" 2>/dev/null)" = "on" ]; then
      : # DND was already on before the game; leave it
    else
      noct notification-dnd-set false
    fi
    rm -f "$dnd_file"
    ;;
  *) echo "usage: $0 start|end" >&2; exit 2 ;;
esac
