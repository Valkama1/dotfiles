# Per-window look toggles, bound in kitty.conf:
#   SUPER+T        see-through: background at SEE_THROUGH opacity, blur off
#   SUPER+SHIFT+T  high contrast: high-contrast.conf palette, fully opaque
#
# Both modes are flags in one per-window state, and every press re-applies the
# whole look as absolute values (never a relative toggle), so opacity, blur and
# colours cannot drift apart. High contrast wins while on; the see-through flag
# is kept and comes back when it is turned off. Blur belongs to Hyprland, so it
# is set on the focused window (the one the key was pressed in) via hyprctl.
# State lives on the Boss, so it lasts as long as this kitty instance.

import json
import os
import subprocess

from kittens.tui.handler import result_handler

SEE_THROUGH = 0.4
PALETTE = os.path.expanduser("~/.config/kitty/high-contrast.conf")


def main(args):
    pass


def set_blur(enabled):
    try:
        active = json.loads(subprocess.run(
            ["hyprctl", "activewindow", "-j"], capture_output=True, text=True, timeout=2).stdout)
        address = active["address"]
    except Exception:
        return
    value = "0" if enabled else "1"
    subprocess.run(["hyprctl", "dispatch",
                    f'hl.dsp.window.set_prop({{ prop = "no_blur", value = "{value}", window = "address:{address}" }})'],
                   capture_output=True, timeout=2)


@result_handler(no_ui=True)
def handle_result(args, answer, target_window_id, boss):
    from kitty.fast_data_types import get_options

    window = boss.window_id_map.get(target_window_id)
    if window is None or len(args) < 2:
        return
    states = boss.__dict__.setdefault("terminal_look", {})
    state = states.setdefault(window.id, {"see_through": False, "saved_colors": None})
    match = f"id:{window.id}"

    if args[1] == "see-through":
        state["see_through"] = not state["see_through"]
    elif args[1] == "contrast":
        if state["saved_colors"] is None:
            current = boss.call_remote_control(window, ("get-colors", "--match", match)) or ""
            state["saved_colors"] = ["=".join(line.split(None, 1)) for line in current.splitlines() if line.strip()]
            boss.call_remote_control(window, ("set-colors", "--match", match, PALETTE))
        else:
            boss.call_remote_control(window, ("set-colors", "--match", match, *state["saved_colors"]))
            state["saved_colors"] = None
    else:
        return

    contrast = state["saved_colors"] is not None
    see_through = state["see_through"] and not contrast
    opacity = 1.0 if contrast else SEE_THROUGH if see_through else get_options().background_opacity
    boss.call_remote_control(window, ("set-background-opacity", "--match", match, str(opacity)))
    set_blur(not see_through)

    if not state["see_through"] and not contrast:
        del states[window.id]
