# Hyprland + Noctalia Restructure — Spec

**Date:** 2026-08-29
**Repo:** `~/.config` (dotfiles, tracked with an allowlist `.gitignore`)

## Goal

Restructure the Hyprland configuration to follow the conventions in the official
wiki, integrate Noctalia cleanly, update the helper scripts to match, and ship a
single script that installs the whole setup on the laptop or any other Arch PC.

## Verified environment

Everything below was checked against the live machine on 2026-08-29.

| Fact | Value |
|------|-------|
| Hyprland | `0.56.2` (hyprlang deprecated since 0.55; Lua is canonical) |
| Lua stubs | `/usr/share/hypr/stubs/hl.meta.lua` present |
| Noctalia installed | `noctalia-shell 4.7.7-3` + `noctalia-qs 0.0.12-1` (v4, Quickshell) |
| Noctalia available | `noctalia 5.0.0_beta.10-1` in Arch `[extra]` |
| Wiki bundle | `~/Documents/hyprland-wiki` (git, 2026-08-26) |
| Noctalia docs | `~/Documents/noctalia-docs` (git, 2026-08-29) |
| AUR helpers | `paru` and `yay` both present |
| Validation tools | `luac`, `lua` present; `shellcheck` in `[extra]` |

All runtime packages the config references are in official repos — no AUR
dependency for the core setup.

## Current state and defects

Read from `~/.config/hypr` on 2026-08-29.

| # | Defect | Evidence |
|---|--------|----------|
| D1 | `hyprland.lua` is 656 lines of raw `hyprconf2lua` output — banner comments, doubled blank lines, dead hyprlang blocks preserved as comments | `hyprland.lua:9-11,216-256` |
| D2 | No use of the wiki's `require()` split; everything in one file | wiki `Configuring/Start.md` §Using Multiple Configuration Files |
| D3 | Colors are regex-scraped out of Noctalia's hyprlang `.conf` by hand-rolled Lua | `hyprland.lua:14-29` |
| D4 | `hyprland.conf` is a dead 3-line legacy stub that only sources the colors `.conf` | `hyprland.conf` |
| D5 | `noctalia/noctalia-colors.lua` is **syntactically invalid Lua** (`col.active = ...` as a table-literal key); nothing requires it, so it fails silently | `noctalia/noctalia-colors.lua:30-33` |
| D6 | `SUPER + V` is bound twice; the second binding silently wins, so the clipboard panel is unreachable | `hyprland.lua:352` vs `:360` |
| D7 | `SUPER + E` runs `alacritty -e yazi`, but **alacritty is not installed** — the bind is dead | `hyprland.lua:344` |
| D8 | Unused locals: `terminal`, `fileManager` (`dolphin`, also not installed), `menu`, `ipc` | `hyprland.lua:60-64,334` |
| D9 | Leftover upstream example `hl.device({ name = "epic-mouse-v1" })` | `hyprland.lua:317-320` |
| D10 | `monitor_toggle.sh` duplicates every monitor spec already in `hosts/default.lua` | `scripts/monitor_toggle.sh:10-11,29` vs `hosts/default.lua:10-16` |
| D11 | Lid-switch binds hardcode the laptop panel spec in the shared config instead of the host module | `hyprland.lua:479-483` |
| D12 | `monitor_state` is machine-specific runtime state but is **tracked in git** | `git ls-files hypr` |
| D13 | `hypr/.venv/` (the `hyprconf2lua` virtualenv, 200+ files) lives inside the config dir | `hypr/.venv/` |
| D14 | Media-key scratch files land in shared `/tmp` with no per-user namespacing | `scripts/media_key.sh:11-13` |
| D15 | Noctalia integration uses only the v4 background layer namespace; bar, panels, dock, OSD and notifications get no blur rule | `hyprland.lua:175-182` |

## Decisions

Confirmed with the user before planning.

- **D-1 — Migrate to Noctalia v5 now.** Target `noctalia 5.0.0_beta.10`, the
  `noctalia msg <command>` IPC form, and the v5 TOML config stack.
- **D-2 — Arch-only installer, full setup.** `pacman` for everything; install
  packages, link dotfiles, register the host monitor profile.
- **D-3 — Preserve keybinds; fix conflicts only.** Keep the vim-style HJKL
  layout and existing muscle memory. Fix only D6 and D7. Do not adopt
  Noctalia's recommended `SUPER+Space` / `SUPER+S` / `SUPER+comma` layout,
  because `SUPER+S` is already the scratchpad toggle.

## Consequences of D-1 the user must accept

1. **v5 is beta.** The package is `5.0.0_beta.10`; the docs state the plugin
   manifest and APIs may still change before v5 is stable.
2. **Settings do not migrate.** v4's `~/.config/noctalia/settings.json` (22 KB)
   is not read by v5. The bar and widget layout is re-declared as TOML — which
   is the maintainability win, since that TOML is dotfile-able.
3. **Both custom plugins are lost.** `arch-updater` and `ip-monitor` are v4 QML
   plugins from `noctalia-dev/noctalia-plugins`. v5 plugins are **Luau scripts
   with a `plugin.toml` manifest** — a different runtime, not a port. Neither
   appears in the v5 official catalog (`noctalia-dev/official-plugins`). They
   may exist in the community source; that can only be checked online.
4. **v4 and v5 coexist.** Per the install docs both may be installed at once.
   v4 is kept installed until the v5 setup is confirmed working, as the
   rollback path.

## Target architecture

### Hyprland

A thin entry point that only wires modules together, per the wiki's `require()`
convention. Each `require()` is its own error scope, so a mistake in one module
cannot take down the rest of the config.

```
~/.config/hypr/
├── .luarc.json              # LSP stubs (wiki §Autocompletions)
├── hyprland.lua             # entry point: requires only
├── conf/
│   ├── env.lua              # environment variables
│   ├── look.lua             # general, decoration, animations, misc, master
│   ├── input.lua            # input, gestures
│   ├── rules.lua            # window / workspace / layer rules
│   ├── binds.lua            # keybinds
│   └── autostart.lua        # hyprland.start hook
├── lib/
│   ├── palette.lua          # loads generated colors, falls back to defaults
│   ├── noctalia.lua         # single indirection point for the Noctalia CLI
│   └── monitors.lua         # host detection, profile apply, lid handling
├── hosts/
│   ├── default.lua          # desktop: gaming / tv profiles
│   └── arch-laptop.lua      # laptop: builtin profile + internal panel spec
├── theme/
│   └── noctalia.lua         # GENERATED by Noctalia, gitignored
└── scripts/
    ├── media-key.sh
    ├── monitor-toggle.sh
    └── screenshot-edit.sh
```

### Noctalia

Hand-written TOML in `~/.config/noctalia/` (the dotfile layer), with the GUI's
own overrides left where v5 puts them, in `~/.local/state/noctalia/settings.toml`.

```
~/.config/noctalia/
├── config.toml              # entry: [include] + theme mode
├── shell.toml               # [shell], screenshot policy
├── theme.toml               # [theme.templates], incl. the Hyprland user template
├── bar.toml                 # bar layout and widgets
├── hooks.toml               # [hooks]
├── plugins.toml             # [plugins] sources and enabled list
└── templates/
    └── hyprland-colors.lua  # template source rendered into hypr/theme/noctalia.lua
```

### Color pipeline

Replaces the hand-rolled parser (D3). Noctalia owns the palette; Hyprland only
consumes it.

```
palette change
  └─ Noctalia renders theme.templates.user.hyprland
       ~/.config/noctalia/templates/hyprland-colors.lua
         └─ writes ~/.config/hypr/theme/noctalia.lua   (a Lua table)
              └─ post_hook: hyprctl reload
                   └─ lib/palette.lua dofile()s it, with a static fallback
```

`dofile` rather than `require`, because `require` caches by module name and the
generated file must be re-read on every reload.

### Install script

`~/.config/install.sh`, tracked (the `.gitignore` allowlist already permits
root-level `*.sh`). Idempotent, `set -euo pipefail`, non-root with `sudo` only
for `pacman`. Works both when the repo *is* `~/.config` and when it is cloned
elsewhere (in which case it symlinks the managed subdirectories into place).

## Requirements

| ID | Requirement |
|----|-------------|
| R1 | Config split into `require()`d modules under `conf/` and `lib/`, per wiki `Start.md` |
| R2 | No generated-tool artifacts: no banner comments, no dead hyprlang comment blocks, no doubled blank lines, no unused locals, no upstream example stanzas |
| R3 | Binds use the wiki's literal `"SUPER + SHIFT + Q"` form, not string concatenation |
| R4 | Colors arrive from a Noctalia user template as Lua; no hand-rolled parsing |
| R5 | Monitor specs are declared exactly once, in the host module; scripts and lid binds reuse them |
| R6 | All Noctalia calls go through `lib/noctalia.lua`, so the CLI form is one line to change |
| R7 | Layer rules cover the full v5 namespace set from the compositor-settings doc |
| R8 | `SUPER + V` conflict resolved; `SUPER + E` points at an installed terminal |
| R9 | Machine-specific state (`monitor-profile`) lives in `$XDG_STATE_HOME`, not in git |
| R10 | Every shell script passes `shellcheck`; every Lua file passes `luac -p` |
| R11 | `install.sh` is idempotent and brings a bare Arch machine to a working session |
| R12 | Every task leaves a bootable session — no commit may break login |

## Out of scope

- Porting `arch-updater` / `ip-monitor` to the v5 Luau plugin API. If the
  community source carries v5 equivalents they get enabled declaratively in
  `plugins.toml`; writing new plugins is a separate project.
- Non-Arch distributions (per D-2).
- Theming of applications beyond what Noctalia's built-in templates already do.
- Removing the v4 packages. That is a final, explicitly-flagged manual step.
