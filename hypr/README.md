# Hyprland configuration

Lua config for Hyprland 0.56+, integrated with Noctalia v5.
Provision a new machine with `../install.sh`.

## Layout

| Path | Responsibility |
|------|----------------|
| `hyprland.lua` | Entry point. `require()` calls only — no settings live here. |
| `conf/env.lua` | Environment variables |
| `conf/look.lua` | Geometry, decoration, animations, layout |
| `conf/input.lua` | Keyboard, pointer, touchpad, gestures |
| `conf/rules.lua` | Window, workspace and layer rules |
| `conf/binds.lua` | Keybinds |
| `conf/autostart.lua` | `hyprland.start` hook |
| `lib/palette.lua` | Loads the Noctalia-generated palette, with a fallback |
| `lib/noctalia.lua` | The only place the Noctalia CLI form is written |
| `lib/monitors.lua` | Host detection, profile application, lid handling |
| `hosts/*.lua` | Per-machine monitor profiles (data only) |
| `theme/noctalia.lua` | **Generated.** Not tracked. |
| `scripts/` | Helpers the binds call |

Each `require()` is its own Lua scope, so an error in one module does not
abort the others.

## Adding a machine

1. Create `hosts/$(uname -n).lua` returning
   `{ internal?, default_profile, profiles }` — copy `hosts/archer.lua`.
2. Run `../install.sh`.

`lib/monitors.lua` picks `hosts/<hostname>.lua` and applies the profile named
in `$XDG_STATE_HOME/hypr/monitor-profile`. A machine with no file of its own
falls back to `hosts/default.lua`, which is deliberately connector-agnostic —
it lights every detected output at its preferred mode. Machine-specific
connector names belong in that machine's own file, never in `default.lua`.

Current hosts:

| File | Machine | Profiles |
|------|---------|----------|
| `archer.lua` | desktop | `gaming` (DP-2 + portrait HDMI-A-2), `couch` (DP-2 + TV HDMI-A-1), `tv` (TV only) |
| `arch-laptop.lua` | laptop | `builtin`, `docked` |
| `default.lua` | anything else | `auto` |

## Monitor profiles & audio (archer)

`scripts/monitor-toggle.sh [profile]` — no argument cycles `gaming → couch → tv`;
with a name it jumps straight there. The TV (HDMI-A-1) hangs off a **Marantz AVR**.

| Profile | Displays | Audio |
|---|---|---|
| `gaming` | DP-2 240 Hz + portrait 32" (HDMI-A-2) | iBasso DAC |
| `couch`  | DP-2 + TV 4K 120 Hz (scale 2, HDR-on-demand) | Marantz 5.1 |
| `tv`     | TV only | Marantz 5.1 |

How audio switching stays robust (it wasn't at first — changing HDMI card profiles at
runtime raced WirePlumber and wedged PipeWire):

- The GPU's HDMI audio card is **pinned permanently** to the AVR's 5.1 profile
  (`alsa_output.pci-0000_03_00.1.hdmi-surround-extra2`, pin 2 = HDMI-A-1) by a custom
  WirePlumber hook, `~/.local/share/wireplumber/scripts/device/pin-profile.lua`, registered
  in `~/.config/wireplumber/wireplumber.conf.d/50-gpu-hdmi-avr.conf`. Stock WirePlumber
  refuses any profile whose port is "not available", and the AVR's port reads unavailable
  whenever the receiver is in standby. The sink therefore always exists (idle while asleep).
- `monitor-toggle.sh` only ever changes the **default sink**. It detects the receiver via
  its ELD (`/proc/asound/cardN/eld#0.2`, monitor name "marantz"). A receiver in standby blips
  its link for a few seconds on every hotplug, so after a switch a bounded follower (10 min,
  cancelled by `gaming`) keeps re-routing to the AVR whenever it is really up — i.e. press
  SUPER+F10 first, then power the receiver on, and audio follows by itself.
- Fallback when the AVR drops: `51-fallback-sinks.conf` disables the iGPU's HDMI audio card
  (nothing is plugged into the motherboard video outputs — it used to win fallback and eat
  audio silently) and gives the iBasso the top `priority.session`.
- Layout/format: 5.1 (`hdmi-surround-extra2`). For 7.1 change the pinned profile to
  `hdmi-surround71-extra2` in both the hook's table and `AVR_SINK` in the script.

State: `$XDG_STATE_HOME/hypr/monitor-profile` (current profile), `…/avr-follow.pid`.
Backups of the pre-2026-09-21 files: `hosts/archer.lua.bak-20260921`,
`scripts/monitor-toggle.sh.bak-20260921`, `README.md.bak-20260921` — delete when happy.

## Colors

Noctalia owns the palette. On every theme change it renders
`~/.config/noctalia/templates/hyprland-colors.lua` into `theme/noctalia.lua`
and runs `hyprctl reload`. `lib/palette.lua` `dofile()`s that table —
`dofile`, not `require`, because `require` caches across reloads — and falls
back to a static dark palette if the file is missing or malformed.

To add a color: add the token to the template **and** to `FALLBACK` in
`lib/palette.lua`. Token names are in the Noctalia template reference.

The built-in `hyprland` Noctalia template is deliberately *not* enabled: it
emits hyprlang, deprecated since 0.55.

## Keybinds

`SUPER` throughout. Notable:

| Key | Action |
|-----|--------|
| `SUPER + Q` / `E` | kitty / kitty running yazi |
| `SUPER + H/J/K/L` | focus; `+SHIFT` move, `+ALT` resize |
| `SUPER + R` / `V` | Noctalia launcher / clipboard |
| `SUPER + SHIFT + V` | type the clipboard (ydotool) |
| `SUPER + S` | scratchpad; `+SHIFT` move there |
| `SUPER + Y` | flip split side-by-side ↔ stacked (togglesplit) |
| `SUPER + T` / `SHIFT + T` | kitty: see-through / high contrast (kitty.conf, not Hyprland) |
| `SUPER + Escape` | lock |
| `SUPER + F10` | cycle monitor profile: gaming → couch → tv (audio follows, see below) |
| `Print` / `SHIFT + Print` | save+copy / annotate in Noctalia's editor |

## Checks

```bash
find . -name '*.lua' -not -path './theme/*' -print0 | xargs -0 -n1 luac -p
shellcheck scripts/*.sh
hyprctl reload && hyprctl configerrors
noctalia config validate
```

Note: `hyprctl layerrules` does not exist on 0.56.2 — check layer rules with
`hyprctl layers` and an empty `hyprctl configerrors` instead.
