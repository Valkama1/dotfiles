# Hyprland + Noctalia Restructure Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Restructure `~/.config/hypr` into wiki-idiomatic Lua modules, migrate Noctalia v4 → v5 with a declarative TOML integration, modernise the helper scripts, and ship one idempotent `install.sh` that provisions the whole setup on any Arch machine.

**Architecture:** `hyprland.lua` becomes a thin entry point that `require()`s focused modules under `conf/` (settings) and `lib/` (reusable logic), which is the split the wiki prescribes and which gives each module its own error scope. Noctalia becomes the single source of truth for colors: it renders a Lua table into `hypr/theme/noctalia.lua` through a user template and reloads Hyprland, replacing the hand-rolled `.conf` parser. Monitor specs are declared once per host in `hosts/*.lua` and consumed by both the config and the toggle script.

**Tech Stack:** Hyprland 0.56.2 (Lua config API), Noctalia 5.0.0_beta.10 (TOML config stack, `noctalia msg` IPC), Bash, `pacman`. Validation with `luac -p`, `shellcheck`, and `hyprctl configerrors`.

**Spec:** `docs/superpowers/specs/2026-08-29-hyprland-noctalia-restructure.md`

## Global Constraints

Every task's requirements implicitly include this section.

- **Hyprland `0.56.2`.** hyprlang is deprecated since 0.55 — Lua only. Never write hyprlang syntax, and never re-create `hyprland.conf`.
- **Noctalia `5.0.0_beta.10-1`** from Arch `[extra]`, package name `noctalia`, binary `noctalia`, IPC form `noctalia msg <command>`. The v4 form `qs -c noctalia-shell ipc call ...` must not appear anywhere in the final tree.
- **v5 is beta.** The plugin manifest and APIs may still change before v5 is stable.
- **Arch Linux only.** `pacman` only; no AUR helper is required — every package below is in an official repo.
- **Keybinds are preserved.** Only two changes are permitted: resolve the double-bound `SUPER + V`, and repoint `SUPER + E` at an installed terminal. Do not adopt Noctalia's recommended bind layout; `SUPER + S` stays the scratchpad toggle.
- **Bind form:** literal strings, `hl.bind("SUPER + SHIFT + Q", ...)`. Never `mainMod .. " + " .. "Q"`.
- **Bind callbacks must not block.** No `io.popen`, no clipboard tools, no sleeps inside a `hl.bind` Lua function — use `hl.dsp.exec_cmd(...)`.
- **Every Lua file passes `luac -p`. Every shell script passes `shellcheck` and starts with `set -euo pipefail`.**
- **Every task ends on a bootable session.** Never commit a state that would fail to log in. `hyprctl configerrors` must be empty before every commit.
- **Do not remove the v4 packages** (`noctalia-shell`, `noctalia-qs`) before Task 12. They are the rollback path.
- Repo is `~/.config`; it uses an allowlist `.gitignore` (`*` then `!` entries). Anything new that must be tracked needs an explicit `!` rule.

---

## File Structure

**Created**

| Path | Responsibility |
|------|----------------|
| `hypr/.luarc.json` | Points the Lua LSP at `/usr/share/hypr/stubs` |
| `hypr/conf/env.lua` | Environment variables only |
| `hypr/conf/look.lua` | `general`, `group`, `decoration`, `animations`, `master`, `misc` |
| `hypr/conf/input.lua` | `input`, gestures |
| `hypr/conf/rules.lua` | Window, workspace and layer rules |
| `hypr/conf/binds.lua` | All keybinds |
| `hypr/conf/autostart.lua` | The `hyprland.start` hook |
| `hypr/lib/palette.lua` | Loads the generated palette; static fallback |
| `hypr/lib/noctalia.lua` | Single indirection point for the Noctalia CLI |
| `hypr/lib/monitors.lua` | Host detection, profile application, lid handling |
| `hypr/scripts/monitor-toggle.sh` | Flips the persisted profile, reloads |
| `hypr/scripts/media-key.sh` | Tap = track change, hold = seek |
| `hypr/scripts/screenshot-edit.sh` | Region → swappy |
| `noctalia/config.toml` | Entry file: `[include]`, `[theme].mode` |
| `noctalia/shell.toml` | `[shell]`, screenshot output policy |
| `noctalia/theme.toml` | `[theme.templates]` incl. the Hyprland user template |
| `noctalia/bar.toml` | Bar layout and widgets |
| `noctalia/hooks.toml` | `[hooks]` |
| `noctalia/plugins.toml` | `[plugins]` sources and enabled list |
| `noctalia/templates/hyprland-colors.lua` | Template rendered into `hypr/theme/noctalia.lua` |
| `install.sh` | The one-shot provisioner |

**Modified**

| Path | Change |
|------|--------|
| `hypr/hyprland.lua` | 656 lines → a `require()` manifest |
| `hypr/hosts/default.lua` | Returns profile data instead of calling `hl.monitor` |
| `hypr/hosts/arch-laptop.lua` | Same, plus an `internal` panel spec |
| `.gitignore` | Track `docs/`, ignore `hypr/theme/`, `hypr/.venv/`, drop dead entries |

**Deleted**

| Path | Reason |
|------|--------|
| `hypr/hyprland.conf` | Dead hyprlang stub (D4) |
| `hypr/noctalia/noctalia-colors.lua` | Syntactically invalid, unreferenced (D5) |
| `hypr/noctalia/noctalia-colors.conf` | Replaced by the Lua template output (D3) |
| `hypr/monitor_state` | Machine state; moves to `$XDG_STATE_HOME` (D12) |
| `hypr/.venv/` | `hyprconf2lua` virtualenv, no longer needed (D13) |
| `hypr/scripts/media_key.sh` | Renamed to `media-key.sh` |
| `hypr/scripts/monitor_toggle.sh` | Renamed to `monitor-toggle.sh`, rewritten |
| `hypr/scripts/screenshot.sh` | Save path moves to Noctalia IPC; edit path becomes `screenshot-edit.sh` |

---

## Task 1: Repo hygiene and rollback point

Establishes a tagged rollback, removes dead and wrongly-tracked files, and opens the `.gitignore` allowlist for the new paths. Nothing here changes runtime behaviour — `hyprland.conf` is dead under 0.56, and `noctalia-colors.lua` is never loaded.

**Files:**
- Modify: `.gitignore`
- Delete: `hypr/hyprland.conf`, `hypr/noctalia/noctalia-colors.lua`, `hypr/monitor_state`, `hypr/.venv/`

**Interfaces:**
- Consumes: nothing.
- Produces: a `pre-restructure` git tag every later task can revert to; a `.gitignore` that tracks `docs/**` and ignores `hypr/theme/` and `hypr/.venv/`.

- [ ] **Step 1: Tag the current working state as the rollback point**

```bash
cd ~/.config
git tag -f pre-restructure
git tag -l pre-restructure
```

Expected: prints `pre-restructure`.

- [ ] **Step 2: Confirm the files about to be deleted are genuinely dead**

```bash
cd ~/.config
# hyprland.conf must not be referenced by any Lua file
grep -rn "hyprland.conf" hypr --include='*.lua' || echo "NOT REFERENCED - safe"
# noctalia-colors.lua must not be required/dofile'd anywhere
grep -rn "noctalia-colors" hypr --include='*.lua' || echo "NOT REFERENCED - safe"
# and it must actually be broken, proving it was never loaded
luac -p hypr/noctalia/noctalia-colors.lua 2>&1 | head -2
```

Expected: the first two greps print their `NOT REFERENCED - safe` fallback (`hyprland.conf` is only named inside `hyprland.lua`'s own comment banner, which is being deleted anyway — if the grep does match, confirm the hit is a comment before continuing). `luac -p` reports a syntax error near `col`, confirming D5.

- [ ] **Step 3: Rewrite `.gitignore`**

```bash
cd ~/.config
cat > .gitignore <<'EOF'
*

!.gitignore

!MangoHud/**
!atuin/**
!docs/**
!hypr/**
!kitty/**
!noctalia/**
!nvim/**
!yazi/**
!.zshrc
!/*.sh

!*/

# Dynamically generated theme/color files - regenerated per machine by Noctalia
hypr/theme/
hypr/hyprtoolkit.conf
noctalia/colors.json
kitty/themes/
yazi/flavors/
spicetify/

# Machine-local runtime state and build artifacts
hypr/.venv/
noctalia/settings.json
EOF
git diff --stat .gitignore
```

Note what changed: `!docs/**` is added so the spec and this plan are tracked; `hypr/noctalia/` is replaced by `hypr/theme/` (the new generated location); `hypr/.venv/` and v4's `noctalia/settings.json` are ignored.

- [ ] **Step 4: Delete the dead files**

```bash
cd ~/.config
git rm --cached hypr/hyprland.conf hypr/monitor_state
rm -f hypr/hyprland.conf hypr/monitor_state
rm -rf hypr/noctalia hypr/.venv
```

`git rm --cached` then `rm` (rather than plain `git rm`) keeps the two operations legible: untrack, then remove from disk.

- [ ] **Step 5: Verify the session still loads**

```bash
hyprctl reload && hyprctl configerrors
```

Expected: `hyprctl reload` prints `ok`, `configerrors` prints nothing. The running config no longer reads the deleted colors file — border colors fall back to the literals baked into `hyprland.lua:26-29` until Task 5 restores the pipeline.

- [ ] **Step 6: Commit**

```bash
cd ~/.config
git add -A
git commit -m "chore(hypr): drop dead hyprlang stub, broken colors lua, and tracked machine state

- hyprland.conf was a 3-line legacy stub; hyprlang is deprecated since 0.56
- noctalia/noctalia-colors.lua never parsed (invalid table-literal keys)
- monitor_state is machine-local; moves to XDG_STATE_HOME in a later task
- .gitignore: track docs/, ignore hypr/theme/ and the hyprconf2lua venv"
```

---

## Task 2: Install Noctalia v5 and its base config

Installs v5 alongside v4 and stands up the hand-written TOML layer so `noctalia msg` is proven working before anything in Hyprland depends on it. v4 stays installed and stays the running shell until Task 8.

**Files:**
- Create: `noctalia/config.toml`, `noctalia/shell.toml`

**Interfaces:**
- Consumes: nothing.
- Produces: a working `noctalia` binary; `~/.config/noctalia/config.toml` as the entry file whose `[include]` list every later Noctalia task appends to; the screenshot output policy that `conf/binds.lua` relies on in Task 7.

- [ ] **Step 1: Install the v5 package**

```bash
sudo pacman -S --needed noctalia
noctalia --version
```

Expected: version `5.0.0_beta.10` or newer. `noctalia-shell` (v4) is a separate package and is left installed.

- [ ] **Step 2: Write the entry config file**

```bash
cat > ~/.config/noctalia/config.toml <<'EOF'
# Noctalia entry config. Hand-written layer; the GUI writes its own overrides
# to ~/.local/state/noctalia/settings.toml, which loads after this and wins.
#
# Every *.toml in this directory autoloads alphabetically. The explicit
# [include] below only pulls in the templates/ subdirectory, which autoload
# does not reach.

[include]
files = [
  "templates/",
]

[theme]
mode             = "dark"
source           = "wallpaper"
wallpaper_scheme = "vibrant"
EOF
```

`source`/`wallpaper_scheme` reproduce the v4 settings (`useWallpaperColors: true`, `generationMethod: "vibrant"`).

- [ ] **Step 3: Write the shell config**

```bash
cat > ~/.config/noctalia/shell.toml <<'EOF'
[shell]
font_family        = "sans-serif"
clipboard_enabled  = true
polkit_agent       = true
avatar_path        = "~/Documents/avatar.jpg"

[shell.screenshot]
# Print binds to `noctalia msg screenshot-region`; this policy decides what
# happens to the capture. The annotate path stays a separate script because
# pipe_to_command is global, not per-invocation.
save_to_file      = true
directory         = "~/Pictures/Screenshots"
copy_to_clipboard = true
freeze_screen     = true
show_cursor       = false
pipe_to_command   = false
EOF
```

`directory` matches the path the current `screenshot.sh` uses, so existing screenshots stay together.

- [ ] **Step 4: Validate the config parses**

```bash
noctalia config validate
```

Expected: no errors. This command reports legacy keys with file, line and column, so a typo surfaces here rather than at first launch.

- [ ] **Step 5: Prove the IPC surface works**

Start v5 in a spare TTY or nested session — do **not** kill the running v4 shell yet:

```bash
noctalia --daemon
noctalia msg status
noctalia msg --help | head -20
```

Expected: `status` prints shell state as JSON. If `--daemon` reports that another shell owns the session, stop v4 first (`pkill -f 'qs -c noctalia-shell'`), run the check, then restart v4 — v5 becomes the permanent shell in Task 8.

- [ ] **Step 6: Commit**

```bash
cd ~/.config
git add noctalia/config.toml noctalia/shell.toml
git commit -m "feat(noctalia): add v5 TOML base config

Installs noctalia 5.x alongside the v4 shell and declares the hand-written
config layer: theme source, shell settings, and the screenshot output policy."
```

---

## Task 3: Lua toolchain, entry point, and the settings modules

The mechanical split. `hyprland.lua` becomes a `require()` manifest; `env`, `look` and `input` move into `conf/` with the generator's artifacts stripped. Behaviour is identical — this is verified by diffing `hyprctl getoption` values before and after.

**Files:**
- Create: `hypr/.luarc.json`, `hypr/conf/env.lua`, `hypr/conf/look.lua`, `hypr/conf/input.lua`
- Modify: `hypr/hyprland.lua`

**Interfaces:**
- Consumes: nothing.
- Produces: `require("conf/env")`, `require("conf/look")`, `require("conf/input")` — each executes for side effects and returns nothing. `hyprland.lua` is the ordered manifest that Tasks 4–8 insert their modules into.

- [ ] **Step 1: Capture the current option values as the regression baseline**

```bash
cd ~/.config
for opt in general:gaps_in general:gaps_out general:border_size \
           decoration:rounding decoration:blur:size decoration:blur:passes \
           input:kb_layout input:follow_mouse input:repeat_rate \
           input:touchpad:scroll_factor master:new_status; do
  printf '%-34s %s\n' "$opt" "$(hyprctl getoption "$opt" | head -1)"
done | tee /tmp/claude-1000/-home-felix--config/ec5540b4-5487-49e4-92bb-e5f95b89fb8f/scratchpad/hypr-baseline.txt
```

Expected: 11 lines. Keep this file — Step 8 diffs against it.

- [ ] **Step 2: Add the LSP stub configuration**

```bash
cat > ~/.config/hypr/.luarc.json <<'EOF'
{
  "workspace": {
    "library": [
      "/usr/share/hypr/stubs"
    ]
  }
}
EOF
```

Per the wiki's Autocompletions section. The stub file `/usr/share/hypr/stubs/hl.meta.lua` was confirmed present.

- [ ] **Step 3: Write `conf/env.lua`**

```bash
mkdir -p ~/.config/hypr/conf
cat > ~/.config/hypr/conf/env.lua <<'EOF'
---@module 'hl'
-- Environment variables.
-- https://wiki.hypr.land/Configuring/Advanced-and-Cool/Environment-variables/

hl.env("XCURSOR_THEME", "BreezeX-RosePine-Linux")
hl.env("XCURSOR_SIZE", 30)

hl.env("HYPRCURSOR_THEME", "rose-pine-hyprcursor")
hl.env("HYPRCURSOR_SIZE", 30)
EOF
```

- [ ] **Step 4: Write `conf/look.lua`**

Colors are still the literals from the old file at this point; Task 5 replaces them with the palette module.

```bash
cat > ~/.config/hypr/conf/look.lua <<'EOF'
---@module 'hl'
-- Appearance: layout geometry, decoration, animations, layout behaviour.
-- https://wiki.hypr.land/Configuring/Basics/Variables/

local c_primary   = "rgba(33ccffee)"
local c_secondary = "rgba(ff5b33ee)"
local c_surface   = "rgba(595959aa)"
local c_error     = "rgba(fd4663ee)"

hl.config({
    general = {
        gaps_in                = 3,
        gaps_out               = 6,
        border_size            = 2,
        ["col.active_border"]   = c_primary,
        ["col.inactive_border"] = c_surface,
    },

    group = {
        ["col.border_active"]         = c_secondary,
        ["col.border_inactive"]       = c_surface,
        ["col.border_locked_active"]  = c_error,
        ["col.border_locked_inactive"] = c_surface,

        groupbar = {
            ["col.active"]         = c_secondary,
            ["col.inactive"]       = c_surface,
            ["col.locked_active"]  = c_error,
            ["col.locked_inactive"] = c_surface,
        },
    },

    decoration = {
        rounding       = 7,
        rounding_power = 2,

        shadow = {
            enabled      = true,
            range        = 4,
            render_power = 3,
            color        = "rgba(1a1a1aee)",
        },

        blur = {
            enabled  = true,
            size     = 3,
            passes   = 2,
            vibrancy = 0.1696,
        },
    },

    animations = {
        enabled = true,
    },

    master = {
        new_status = "master",
    },

    misc = {
        force_default_wallpaper = -1,
        disable_hyprland_logo   = false,
    },
})

-- https://wiki.hypr.land/Configuring/Advanced-and-Cool/Animations/
hl.curve("easeOutQuint",   { type = "bezier", points = { { 0.23, 1 },    { 0.32, 1 } } })
hl.curve("easeInOutCubic", { type = "bezier", points = { { 0.65, 0.05 }, { 0.36, 1 } } })
hl.curve("linear",         { type = "bezier", points = { { 0, 0 },       { 1, 1 } } })
hl.curve("almostLinear",   { type = "bezier", points = { { 0.5, 0.5 },   { 0.75, 1 } } })
hl.curve("quick",          { type = "bezier", points = { { 0.15, 0 },    { 0.1, 1 } } })

hl.animation({ leaf = "global",        enabled = true, speed = 10,   bezier = "default" })
hl.animation({ leaf = "border",        enabled = true, speed = 5.39, bezier = "easeOutQuint" })
hl.animation({ leaf = "windows",       enabled = true, speed = 4.79, bezier = "easeOutQuint" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 4.1,  bezier = "easeOutQuint", style = "popin 87%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 1.49, bezier = "linear",       style = "popin 87%" })
hl.animation({ leaf = "fadeIn",        enabled = true, speed = 1.73, bezier = "almostLinear" })
hl.animation({ leaf = "fadeOut",       enabled = true, speed = 1.46, bezier = "almostLinear" })
hl.animation({ leaf = "fade",          enabled = true, speed = 3.03, bezier = "quick" })
hl.animation({ leaf = "layers",        enabled = true, speed = 3.81, bezier = "easeOutQuint" })
hl.animation({ leaf = "layersIn",      enabled = true, speed = 4,    bezier = "easeOutQuint", style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true, speed = 1.5,  bezier = "linear",       style = "fade" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true, speed = 1.79, bezier = "almostLinear" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.39, bezier = "almostLinear" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 1.21, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 1.94, bezier = "almostLinear", style = "fade" })
hl.animation({ leaf = "zoomFactor",    enabled = true, speed = 7,    bezier = "quick" })
EOF
```

The five separate `hl.config({...})` calls from the generated file are merged into one; the generator emitted one call per hyprlang block, which has no meaning in Lua.

- [ ] **Step 5: Write `conf/input.lua`**

The `epic-mouse-v1` device stanza (D9) is dropped — it is upstream example text for a mouse that does not exist on either machine.

```bash
cat > ~/.config/hypr/conf/input.lua <<'EOF'
---@module 'hl'
-- Keyboard, pointer and touchpad.
-- https://wiki.hypr.land/Configuring/Basics/Variables/#input

hl.config({
    input = {
        kb_layout     = "us,se,jp",
        kb_options    = "grp:win_space_toggle",
        follow_mouse  = 0,
        accel_profile = "flat",
        sensitivity   = 0,
        repeat_rate   = 70,
        repeat_delay  = 300,

        touchpad = {
            scroll_factor  = 0.2,
            natural_scroll = false,
        },
    },
})

-- https://wiki.hypr.land/Configuring/Advanced-and-Cool/Gestures/
hl.gesture({
    fingers   = 3,
    direction = "horizontal",
    action    = "workspace",
})
EOF
```

The empty `kb_variant`, `kb_model` and `kb_rules` keys are dropped — an empty string is the default, so setting it is noise.

- [ ] **Step 6: Reduce `hyprland.lua` to a manifest**

The remaining sections (binds, rules, autostart, monitors) are still needed, so they are appended verbatim from the old file for now and extracted in Tasks 4–8. Build the new entry point by keeping the old body under a temporary require-free tail:

```bash
cd ~/.config/hypr
# Keep the sections not yet extracted: monitors (37-48), binds (330-491),
# rules (499-650), autostart (652-656).
sed -n '36,48p'   hyprland.lua >  /tmp/claude-1000/-home-felix--config/ec5540b4-5487-49e4-92bb-e5f95b89fb8f/scratchpad/tail-monitors.lua
sed -n '330,491p' hyprland.lua >  /tmp/claude-1000/-home-felix--config/ec5540b4-5487-49e4-92bb-e5f95b89fb8f/scratchpad/tail-binds.lua
sed -n '499,656p' hyprland.lua >  /tmp/claude-1000/-home-felix--config/ec5540b4-5487-49e4-92bb-e5f95b89fb8f/scratchpad/tail-rules.lua
```

Then write the new entry point:

```bash
cd ~/.config/hypr
{
  cat <<'EOF'
---@module 'hl'
-- Hyprland entry point.
--
-- Each require() runs in its own Lua scope, so an error in one module does not
-- abort the others. Order matters: appearance and input before binds and rules.
-- https://wiki.hypr.land/Configuring/Start/#using-multiple-configuration-files

require("conf/env")
require("conf/look")
require("conf/input")

-- TODO(task-4..8): extracted into conf/rules.lua, conf/binds.lua,
-- conf/autostart.lua and lib/monitors.lua.
EOF
  cat /tmp/claude-1000/-home-felix--config/ec5540b4-5487-49e4-92bb-e5f95b89fb8f/scratchpad/tail-monitors.lua
  cat /tmp/claude-1000/-home-felix--config/ec5540b4-5487-49e4-92bb-e5f95b89fb8f/scratchpad/tail-binds.lua
  cat /tmp/claude-1000/-home-felix--config/ec5540b4-5487-49e4-92bb-e5f95b89fb8f/scratchpad/tail-rules.lua
} > hyprland.lua.new
mv hyprland.lua.new hyprland.lua
```

The `mainMod` and `ipc` locals the binds tail depends on are inside the `330,491` range, so the tail is self-contained. If `luac -p` in the next step reports an undefined-looking construct, widen the `sed` range rather than hand-editing.

> **Expected temporary regression:** the Noctalia layer rule lives at old
> `hyprland.lua:175-182`, inside the dropped range, and is not restored until
> Task 4. Between these two commits the shell surfaces lose their blur. The
> session is fully functional; this is cosmetic and one commit long.

- [ ] **Step 7: Syntax-check every Lua file**

```bash
cd ~/.config/hypr
find . -name '*.lua' -not -path './theme/*' -print0 | xargs -0 -n1 luac -p && echo "ALL LUA OK"
```

Expected: `ALL LUA OK`.

- [ ] **Step 8: Reload and diff against the baseline**

```bash
hyprctl reload && hyprctl configerrors
for opt in general:gaps_in general:gaps_out general:border_size \
           decoration:rounding decoration:blur:size decoration:blur:passes \
           input:kb_layout input:follow_mouse input:repeat_rate \
           input:touchpad:scroll_factor master:new_status; do
  printf '%-34s %s\n' "$opt" "$(hyprctl getoption "$opt" | head -1)"
done > /tmp/claude-1000/-home-felix--config/ec5540b4-5487-49e4-92bb-e5f95b89fb8f/scratchpad/hypr-after.txt
diff /tmp/claude-1000/-home-felix--config/ec5540b4-5487-49e4-92bb-e5f95b89fb8f/scratchpad/hypr-baseline.txt \
     /tmp/claude-1000/-home-felix--config/ec5540b4-5487-49e4-92bb-e5f95b89fb8f/scratchpad/hypr-after.txt \
  && echo "NO BEHAVIOUR CHANGE"
```

Expected: `configerrors` empty, `diff` silent, `NO BEHAVIOUR CHANGE` printed. A difference here means the split changed a value — fix the module, do not update the baseline.

- [ ] **Step 9: Commit**

```bash
cd ~/.config
git add hypr/.luarc.json hypr/conf hypr/hyprland.lua
git commit -m "refactor(hypr): split env, look and input into conf/ modules

hyprland.lua becomes a require() manifest per the wiki's multi-file
convention. Merges the generator's one-block-per-config calls, drops the
epic-mouse-v1 example device and the empty kb_* defaults. Verified
no-behaviour-change by diffing hyprctl getoption before and after."
```

---

## Task 4: Window, workspace and layer rules

Extracts the rules and upgrades the Noctalia layer rule from the single v4 background namespace to the full v5 surface set, so the bar, panels, dock, OSD, notifications and window switcher all get blur.

**Files:**
- Create: `hypr/conf/rules.lua`
- Modify: `hypr/hyprland.lua`

**Interfaces:**
- Consumes: `require("conf/rules")` is added to the manifest.
- Produces: nothing importable; executes for side effects.

- [ ] **Step 1: Record the current rule count as a baseline**

```bash
hyprctl layerrules | wc -l
```

Note the number. The v5 rule replaces one v4 rule with one broader rule, so the count stays the same but the namespace changes.

- [ ] **Step 2: Write `conf/rules.lua`**

```bash
cat > ~/.config/hypr/conf/rules.lua <<'EOF'
---@module 'hl'
-- Window, workspace and layer rules.
-- https://wiki.hypr.land/Configuring/Basics/Window-Rules/
-- https://wiki.hypr.land/Configuring/Basics/Workspace-Rules/

--- Compositor behaviour -----------------------------------------------------

hl.window_rule({
    name           = "suppress-maximize-events",
    match          = { class = ".*" },
    suppress_event = "maximize",
})

-- Empty-class, empty-title XWayland surfaces are drag placeholders; focusing
-- them breaks drag-and-drop out of XWayland apps.
hl.window_rule({
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },
    no_focus = true,
})

--- Noctalia ----------------------------------------------------------------

-- Blur every Noctalia layer surface, and disable Hyprland's own layer
-- animations for them so they do not fight Noctalia's animations.
-- Namespace list from the Noctalia v5 Hyprland compositor-settings doc.
hl.layer_rule({
    name  = "noctalia",
    match = {
        namespace = "^noctalia-(bar-.+|notification|dock|panel|attached-panel|osd|window-switcher)$",
    },
    no_anim      = true,
    ignore_alpha = 0.5,
    blur         = true,
    blur_popups  = true,
})

hl.window_rule({
    name  = "noctalia-settings",
    match = { class = "dev.noctalia.Noctalia" },
    float = true,
    size  = { 1080, 920 },
})

--- Applications ------------------------------------------------------------

hl.window_rule({
    name  = "move-hyprland-run",
    match = { class = "hyprland-run" },
    float = true,
    move  = { 20, "monitor_h-120" },
})

-- Omega overlay one-liners compile to a randomised *.out binary name.
hl.window_rule({
    name  = "omega-overlay",
    match = { class = "^(.*\\.out.*)$" },
    float             = true,
    pin               = true,
    no_blur           = true,
    no_shadow         = true,
    no_anim           = true,
    border_size       = 0,
    rounding          = 0,
    opaque            = false,
    no_focus          = true,
    no_initial_focus  = true,
    suppress_event    = "maximize",
})

-- Keep cs2 tiled so it cannot bury the overlay above it.
hl.window_rule({
    name  = "cs2-game-rules",
    match = { class = "^(cs2)$" },
    tile             = true,
    fullscreen_state = "0 0",
    suppress_event   = "fullscreen maximize activate activatefocus",
})

hl.window_rule({
    name  = "seenmate",
    match = { class = "^(SeenMate)$" },
    float             = true,
    size              = { 400, 400 },
    move              = { 550, 35 },
    keep_aspect_ratio = true,
    no_blur           = true,
    decorate          = false,
    pin               = true,
})

hl.window_rule({
    name  = "seenmate-dashboard",
    match = { class = "^(seenmate_dashboard)$" },
    float             = true,
    workspace         = 10,
    no_focus          = true,
    no_initial_focus  = true,
})

--- Quality of life ---------------------------------------------------------

hl.window_rule({
    name  = "pip-float",
    match = { title = "Picture-in-Picture" },
    float = true,
    pin   = true,
})

hl.window_rule({
    name   = "polkit-float",
    match  = { class = "polkit-.*" },
    float  = true,
    center = true,
})

for _, title in ipairs({ "Open File", "Save As" }) do
    hl.window_rule({
        name  = "dialog-float-" .. title:lower():gsub("%s+", "-"),
        match = { title = title },
        float = true,
    })
end

--- Smart gaps --------------------------------------------------------------
-- No gaps or borders when a workspace holds a single tiled or fullscreen window.

for _, workspace in ipairs({ "w[tv1]", "f[1]" }) do
    hl.workspace_rule({
        workspace = workspace,
        gaps_out  = 0,
        gaps_in   = 0,
    })

    hl.window_rule({
        name        = "smart-gaps-" .. workspace:gsub("[%[%]]", ""),
        match       = { workspace = workspace },
        border_size = 0,
        rounding    = 0,
    })
end
EOF
```

The two `dialog-float` rules and the four smart-gaps rules become loops — same emitted rules, but a new dialog title is one list entry rather than a copy-pasted block. The rule names generated by the smart-gaps loop are `smart-gaps-wtv1` and `smart-gaps-f1`, matching the old hand-written names.

- [ ] **Step 3: Wire it into the manifest and delete the inlined copies**

Replace the `TODO(task-4..8)` comment line in `hypr/hyprland.lua` with:

```lua
require("conf/rules")
```

Then delete from `hyprland.lua` everything from the `-- See https://wiki.hypr.land/Configuring/Window-Rules/` comment down to (but not including) the `-- Autostart` comment — that is the rules block now living in `conf/rules.lua`. The autostart hook and the monitor/bind tails stay.

- [ ] **Step 4: Syntax-check**

```bash
cd ~/.config/hypr
find . -name '*.lua' -not -path './theme/*' -print0 | xargs -0 -n1 luac -p && echo "ALL LUA OK"
```

Expected: `ALL LUA OK`.

- [ ] **Step 5: Reload and verify the rules registered**

```bash
hyprctl reload && hyprctl configerrors
hyprctl layerrules | grep -c noctalia
hyprctl layerrules | grep noctalia
```

Expected: `configerrors` empty; exactly one Noctalia layer rule, and its namespace is the long `^noctalia-(bar-.+|...)$` pattern, not `noctalia-background-.*$`.

- [ ] **Step 6: Verify a rule actually applies**

```bash
kitty --class hyprland-run -e sleep 5 &
sleep 1
hyprctl clients -j | grep -A2 '"class": "hyprland-run"' | grep floating
```

Expected: `"floating": true`. The window closes itself after 5s.

- [ ] **Step 7: Commit**

```bash
cd ~/.config
git add hypr/conf/rules.lua hypr/hyprland.lua
git commit -m "refactor(hypr): extract rules and cover all Noctalia v5 surfaces

Moves window/workspace/layer rules to conf/rules.lua. Replaces the v4
noctalia-background-* layer rule with the v5 namespace set so bar, panels,
dock, OSD, notifications and the window switcher are blurred, and adds the
float rule for the v5 settings window."
```

---

## Task 5: Palette pipeline

Replaces the hand-rolled `.conf` regex parser (D3) with a Noctalia user template that emits a Lua table, plus a loader with a static fallback so a missing or half-written theme file can never break the session.

**Files:**
- Create: `noctalia/templates/hyprland-colors.lua`, `noctalia/theme.toml`, `hypr/lib/palette.lua`
- Modify: `hypr/conf/look.lua`

**Interfaces:**
- Consumes: `noctalia/config.toml`'s `[include]` already lists `templates/`.
- Produces: `require("lib/palette")` returns a table with exactly these seven string keys, each an `rgb(rrggbb)` literal: `primary`, `secondary`, `tertiary`, `error`, `surface`, `surface_lowest`, `on_surface`. `conf/look.lua` is the only consumer.

- [ ] **Step 1: Write the template source**

```bash
mkdir -p ~/.config/noctalia/templates
cat > ~/.config/noctalia/templates/hyprland-colors.lua <<'EOF'
-- GENERATED BY NOCTALIA - DO NOT EDIT.
-- Source: ~/.config/noctalia/templates/hyprland-colors.lua
-- Consumed by: ~/.config/hypr/lib/palette.lua
return {
    primary        = "rgb({{ colors.primary.default.hex_stripped }})",
    secondary      = "rgb({{ colors.secondary.default.hex_stripped }})",
    tertiary       = "rgb({{ colors.tertiary.default.hex_stripped }})",
    error          = "rgb({{ colors.error.default.hex_stripped }})",
    surface        = "rgb({{ colors.surface.default.hex_stripped }})",
    surface_lowest = "rgb({{ colors.surface_container_lowest.default.hex_stripped }})",
    on_surface     = "rgb({{ colors.on_surface.default.hex_stripped }})",
}
EOF
```

`hex_stripped` renders `rrggbb` with no `#`, which is exactly what Hyprland's `rgb()` literal wants. All seven token names are from the Material token table in the v5 template reference.

- [ ] **Step 2: Register the template**

```bash
cat > ~/.config/noctalia/theme.toml <<'EOF'
[theme.templates]
enable_builtin_templates   = true
enable_community_templates = false
# Filled in by the next step from `noctalia theme --list-templates`.
builtin_ids                = []
community_ids              = []

# Renders the live palette into a Lua table Hyprland can load, then reloads
# the compositor so borders follow the wallpaper.
[theme.templates.user.hyprland]
input_path  = "$XDG_CONFIG_HOME/noctalia/templates/hyprland-colors.lua"
output_path = "$XDG_CONFIG_HOME/hypr/theme/noctalia.lua"
post_hook   = "hyprctl reload"
EOF
```

- [ ] **Step 3: Discover and fill in the built-in template ids**

```bash
noctalia theme --list-templates
```

From the printed list, set `builtin_ids` in `~/.config/noctalia/theme.toml` to the ids matching the apps that v4 had enabled and that are still installed: kitty, cava, yazi, gtk, qt, hyprtoolkit, kcolorscheme, discord, spicetify, zed, starship. Use the exact ids the command prints — do not guess names from the v4 `settings.json`, whose ids belong to a different template catalog. Omit any app that is not installed on this machine.

- [ ] **Step 4: Render the template and inspect the output**

```bash
mkdir -p ~/.config/hypr/theme
noctalia msg templates-apply
cat ~/.config/hypr/theme/noctalia.lua
luac -p ~/.config/hypr/theme/noctalia.lua && echo "GENERATED LUA VALID"
```

Expected: a seven-key Lua table of `rgb(...)` literals, and `GENERATED LUA VALID`.

- [ ] **Step 5: Write the loader**

```bash
mkdir -p ~/.config/hypr/lib
cat > ~/.config/hypr/lib/palette.lua <<'EOF'
---@module 'hl'
-- Noctalia's palette, as Hyprland color literals.
--
-- Noctalia renders theme/noctalia.lua from a user template on every palette
-- change and then runs `hyprctl reload`. dofile() rather than require(),
-- because require() caches by module name and would keep serving the palette
-- from the first load of the session.
--
-- Any missing or malformed key falls back to the static Noctalia dark
-- palette, so a partially-written file during a theme switch cannot leave
-- Hyprland with nil colors.

local FALLBACK = {
    primary        = "rgb(677ae4)",
    secondary      = "rgb(875cd6)",
    tertiary       = "rgb(cf6ebb)",
    error          = "rgb(fd4663)",
    surface        = "rgb(10142d)",
    surface_lowest = "rgb(080a17)",
    on_surface     = "rgb(f2f2f3)",
}

local ok, generated = pcall(dofile, os.getenv("HOME") .. "/.config/hypr/theme/noctalia.lua")

local palette = {}
for key, fallback in pairs(FALLBACK) do
    local value = ok and type(generated) == "table" and generated[key] or nil
    palette[key] = type(value) == "string" and value or fallback
end

return palette
EOF
```

- [ ] **Step 6: Consume the palette in `conf/look.lua`**

Replace the four hardcoded color locals at the top of `~/.config/hypr/conf/look.lua`:

```lua
local c_primary   = "rgba(33ccffee)"
local c_secondary = "rgba(ff5b33ee)"
local c_surface   = "rgba(595959aa)"
local c_error     = "rgba(fd4663ee)"
```

with:

```lua
local palette = require("lib/palette")

local c_primary   = palette.primary
local c_secondary = palette.secondary
local c_surface   = palette.surface
local c_error     = palette.error
```

The rest of the file is unchanged — the four locals are already used everywhere the colors appear.

- [ ] **Step 7: Verify the colors reach the compositor**

```bash
cd ~/.config/hypr
find . -name '*.lua' -not -path './theme/*' -print0 | xargs -0 -n1 luac -p && echo "ALL LUA OK"
hyprctl reload && hyprctl configerrors
echo "--- generated ---"; grep primary ~/.config/hypr/theme/noctalia.lua
echo "--- live ---";      hyprctl getoption general:col.active_border
```

Expected: the live `col.active_border` matches the `primary` value in the generated file (hyprctl prints it as a decimal/hex integer — convert the `rgb(rrggbb)` hex to confirm they are the same color).

- [ ] **Step 8: Verify the fallback path**

```bash
mv ~/.config/hypr/theme/noctalia.lua ~/.config/hypr/theme/noctalia.lua.bak
hyprctl reload && hyprctl configerrors
hyprctl getoption general:col.active_border
mv ~/.config/hypr/theme/noctalia.lua.bak ~/.config/hypr/theme/noctalia.lua
hyprctl reload
```

Expected: with the file gone, `configerrors` is still empty and the border color is the fallback `rgb(677ae4)`. This is the test the old regex parser could not pass.

- [ ] **Step 9: Verify the end-to-end reload hook**

```bash
noctalia msg wallpaper-next
sleep 2
grep primary ~/.config/hypr/theme/noctalia.lua
hyprctl getoption general:col.active_border
```

Expected: the generated primary changed with the new wallpaper, and the live border color followed it without any manual reload — the template's `post_hook` did it.

- [ ] **Step 10: Commit**

```bash
cd ~/.config
git add noctalia/templates noctalia/theme.toml hypr/lib/palette.lua hypr/conf/look.lua
git commit -m "feat(theme): drive Hyprland colors from a Noctalia Lua template

Replaces the hand-rolled regex parser over Noctalia's hyprlang .conf with a
user template that renders a Lua table, loaded via dofile so it survives
hyprctl reload. Missing or malformed keys fall back to the static dark
palette, so a partial write during a theme switch cannot break the session."
```

---

## Task 6: Host monitor profiles

Declares monitor specs exactly once (D5/R5). Host modules become data; `lib/monitors.lua` applies them; the toggle script only flips a state file. This deletes the duplicated `hyprctl eval` monitor specs from the script and the hardcoded panel spec from the lid binds.

**Files:**
- Create: `hypr/lib/monitors.lua`, `hypr/scripts/monitor-toggle.sh`
- Modify: `hypr/hosts/default.lua`, `hypr/hosts/arch-laptop.lua`, `hypr/hyprland.lua`
- Delete: `hypr/scripts/monitor_toggle.sh`

**Interfaces:**
- Consumes: nothing.
- Produces: `require("lib/monitors")` returns a table with:
  - `host` — the loaded host table
  - `read_profile() -> string` — the persisted profile name, or the host default
  - `apply(name?)` — applies a profile's `hl.monitor` specs
  - `set_internal(enabled: boolean)` — enables/disables the host's built-in panel; a no-op on hosts with no `internal` key
- Host modules return `{ internal? = <spec>, default_profile = <string>, profiles = { [name] = { <spec>, ... } } }` where a spec is an `hl.monitor` argument table.
- State file: `$XDG_STATE_HOME/hypr/monitor-profile` (default `~/.local/state/hypr/monitor-profile`), one profile name per line. `conf/binds.lua` (Task 7) calls `set_internal`.

- [ ] **Step 1: Write the desktop host module**

```bash
cat > ~/.config/hypr/hosts/default.lua <<'EOF'
-- Desktop monitor profiles.
-- Selected by ~/.config/hypr/lib/monitors.lua; switched by
-- ~/.config/hypr/scripts/monitor-toggle.sh.
return {
    default_profile = "gaming",

    profiles = {
        -- Desk: main 240Hz panel plus a portrait secondary above-left.
        gaming = {
            { output = "DP-2",     mode = "2560x1440@240", position = "auto",   scale = "auto" },
            { output = "HDMI-A-2", mode = "2560x1440@144", position = "0x-550", scale = 1, transform = 1 },
            { output = "HDMI-A-1", disabled = true },
        },

        -- Couch: TV only.
        tv = {
            { output = "DP-2",     disabled = true },
            { output = "HDMI-A-2", disabled = true },
            { output = "HDMI-A-1", mode = "3840x2160@120", position = "auto", scale = 1 },
        },
    },
}
EOF
```

- [ ] **Step 2: Write the laptop host module**

```bash
cat > ~/.config/hypr/hosts/arch-laptop.lua <<'EOF'
-- Laptop monitor profiles (Lenovo 2.8K 90Hz panel).
-- `internal` is the built-in panel spec, reused by the lid-switch binds so the
-- resolution is declared exactly once.
local internal = {
    output   = "eDP-1",
    mode     = "2880x1800@90",
    position = "auto",
    scale    = 1.5,
}

return {
    internal        = internal,
    default_profile = "builtin",

    profiles = {
        -- Built-in panel, plus a catch-all so any external monitor lights up.
        builtin = {
            internal,
            { output = "", mode = "preferred", position = "auto", scale = "auto" },
        },

        -- Lid shut on a dock: externals only.
        docked = {
            { output = "eDP-1", disabled = true },
            { output = "",      mode = "preferred", position = "auto", scale = "auto" },
        },
    },
}
EOF
```

Leaving `output` empty defines the fallback rule for any unmatched monitor, per the wiki's Monitors page.

- [ ] **Step 3: Write `lib/monitors.lua`**

```bash
cat > ~/.config/hypr/lib/monitors.lua <<'EOF'
---@module 'hl'
-- Host-aware monitor configuration.
--
-- Monitor specs live in hosts/<hostname>.lua (falling back to hosts/default.lua)
-- and are declared exactly once there. This module selects the active profile
-- and applies it; scripts/monitor-toggle.sh only writes the state file and
-- asks Hyprland to reload.

local M = {}

local HOSTS_DIR  = os.getenv("HOME") .. "/.config/hypr/hosts/"
local STATE_DIR  = (os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")) .. "/hypr"
local STATE_FILE = STATE_DIR .. "/monitor-profile"

-- Runs at config-load time, never inside a bind callback, so popen is safe here.
local function hostname()
    local handle = io.popen("uname -n")
    if not handle then
        return "default"
    end
    local name = handle:read("*l")
    handle:close()
    return (name and name ~= "") and name or "default"
end

local function load_host()
    local path = HOSTS_DIR .. hostname() .. ".lua"
    local probe = io.open(path, "r")
    if probe then
        probe:close()
    else
        path = HOSTS_DIR .. "default.lua"
    end

    local ok, host = pcall(dofile, path)
    if ok and type(host) == "table" and type(host.profiles) == "table" then
        return host
    end

    -- Last resort: let Hyprland auto-detect rather than leave the user blind.
    return {
        default_profile = "auto",
        profiles = {
            auto = { { output = "", mode = "preferred", position = "auto", scale = "auto" } },
        },
    }
end

M.host = load_host()

--- Name of the profile to use: the persisted choice if it is valid, else the
--- host default.
---@return string
function M.read_profile()
    local file = io.open(STATE_FILE, "r")
    if not file then
        return M.host.default_profile
    end

    local name = file:read("*l")
    file:close()
    name = name and name:gsub("%s+", "") or ""

    if name ~= "" and M.host.profiles[name] then
        return name
    end
    return M.host.default_profile
end

--- Apply a profile's monitor specs.
---@param name string|nil defaults to read_profile()
function M.apply(name)
    local profile = M.host.profiles[name or M.read_profile()]
    if not profile then
        return
    end
    for _, spec in ipairs(profile) do
        hl.monitor(spec)
    end
end

--- Enable or disable the host's built-in panel. No-op without an `internal` spec.
---@param enabled boolean
function M.set_internal(enabled)
    local internal = M.host.internal
    if not internal then
        return
    end
    if enabled then
        hl.monitor(internal)
    else
        hl.monitor({ output = internal.output, disabled = true })
    end
end

return M
EOF
```

- [ ] **Step 4: Wire it into the manifest**

In `~/.config/hypr/hyprland.lua`, add below `require("conf/env")`:

```lua
require("lib/monitors").apply()
```

Monitors are applied before appearance so the outputs exist when rules referencing them load. Then delete the inlined monitor block from `hyprland.lua` — the `local host_handle = io.popen("uname -n")` stanza through its `dofile(... "hosts/default.lua")` else-branch.

- [ ] **Step 5: Seed the state file and reload**

```bash
mkdir -p "${XDG_STATE_HOME:-$HOME/.local/state}/hypr"
printf 'gaming\n' > "${XDG_STATE_HOME:-$HOME/.local/state}/hypr/monitor-profile"
cd ~/.config/hypr
find . -name '*.lua' -not -path './theme/*' -print0 | xargs -0 -n1 luac -p && echo "ALL LUA OK"
hyprctl reload && hyprctl configerrors
hyprctl monitors -j | grep -E '"name"|"disabled"'
```

Expected: on the desktop, `DP-2` and `HDMI-A-2` active, `HDMI-A-1` disabled. On the laptop the state file name is irrelevant — `builtin` is the only sensible profile and `read_profile` falls back to it.

- [ ] **Step 6: Write the new toggle script**

```bash
cat > ~/.config/hypr/scripts/monitor-toggle.sh <<'EOF'
#!/usr/bin/env bash
# Flip between the desktop's monitor profiles.
#
# Profiles are declared in ~/.config/hypr/hosts/<hostname>.lua. This script
# only persists the choice and reloads; lib/monitors.lua does the applying, so
# monitor specs are never duplicated here.
set -euo pipefail

state_dir="${XDG_STATE_HOME:-$HOME/.local/state}/hypr"
state_file="$state_dir/monitor-profile"
mkdir -p "$state_dir"

current="gaming"
if [[ -r "$state_file" ]]; then
    current="$(<"$state_file")"
fi

case "$current" in
    gaming) next="tv" ;;
    *)      next="gaming" ;;
esac

printf '%s\n' "$next" > "$state_file"
hyprctl reload
hyprctl dispatch dpms on

case "$next" in
    tv)     notify-send -a "Monitors" "Couch setup" "HDMI-A-1 is active." ;;
    gaming) notify-send -a "Monitors" "Desk setup" "DP-2 and HDMI-A-2 are active." ;;
esac
EOF
chmod +x ~/.config/hypr/scripts/monitor-toggle.sh
rm -f ~/.config/hypr/scripts/monitor_toggle.sh
```

39 lines of duplicated `hyprctl eval` monitor specs become 5 lines of state handling.

- [ ] **Step 7: Lint and test the toggle**

```bash
shellcheck ~/.config/hypr/scripts/monitor-toggle.sh && echo "SHELLCHECK CLEAN"
~/.config/hypr/scripts/monitor-toggle.sh
cat "${XDG_STATE_HOME:-$HOME/.local/state}/hypr/monitor-profile"
hyprctl monitors -j | grep -E '"name"'
~/.config/hypr/scripts/monitor-toggle.sh   # toggle back
```

Expected on the desktop: `SHELLCHECK CLEAN`; after the first run the state file reads `tv` and only `HDMI-A-1` is listed; after the second it reads `gaming` and the two desk monitors are back. On the laptop the script is a no-op beyond writing the file, since neither profile name exists there and `read_profile` falls back to `builtin` — this is expected.

- [ ] **Step 8: Commit**

```bash
cd ~/.config
git add hypr/hosts hypr/lib/monitors.lua hypr/scripts/monitor-toggle.sh hypr/hyprland.lua
git add -u hypr/scripts
git commit -m "refactor(hypr): declare monitor specs once per host

Host modules become data; lib/monitors.lua selects and applies a profile.
monitor-toggle.sh drops its duplicated hyprctl eval monitor specs and only
persists the profile to XDG_STATE_HOME, then reloads. Adds set_internal so
the lid binds stop hardcoding the laptop panel spec."
```

---

## Task 7: Noctalia CLI indirection and keybinds

Extracts the binds, converts every Noctalia call to the v5 `noctalia msg` form behind one indirection module, and fixes the two live bind bugs. No key is relocated.

**Files:**
- Create: `hypr/lib/noctalia.lua`, `hypr/conf/binds.lua`
- Modify: `hypr/hyprland.lua`

**Interfaces:**
- Consumes: `require("lib/monitors")` (`set_internal`), `require("lib/noctalia")`.
- Produces: `require("lib/noctalia")` returns `{ bin = "noctalia", msg = function(command) -> string, dispatch = function(command) -> dispatcher }`. `msg("panel-toggle launcher")` returns the string `"noctalia msg panel-toggle launcher"`. `conf/autostart.lua` (Task 8) uses `.bin`.

- [ ] **Step 1: Write the indirection module**

```bash
cat > ~/.config/hypr/lib/noctalia.lua <<'EOF'
---@module 'hl'
-- Every call into Noctalia goes through here, so the CLI form is one line to
-- change if it moves again (v4 used `qs -c noctalia-shell ipc call ...`).
-- Command vocabulary: https://noctalia.dev/noctalia/ipc/

local M = {}

M.bin = "noctalia"

--- Full shell command for a Noctalia IPC call.
---@param command string e.g. "panel-toggle launcher"
---@return string
function M.msg(command)
    return M.bin .. " msg " .. command
end

--- exec_cmd dispatcher for a Noctalia IPC call.
---@param command string
function M.dispatch(command)
    return hl.dsp.exec_cmd(M.msg(command))
end

return M
EOF
```

- [ ] **Step 2: Write `conf/binds.lua`**

```bash
cat > ~/.config/hypr/conf/binds.lua <<'EOF'
---@module 'hl'
-- Keybinds. SUPER is the modifier throughout.
-- https://wiki.hypr.land/Configuring/Basics/Binds/

local monitors = require("lib/monitors")
local noctalia = require("lib/noctalia")

local SCRIPTS = "~/.config/hypr/scripts/"

--- Applications ------------------------------------------------------------

hl.bind("SUPER + Q", hl.dsp.exec_cmd("kitty"))
hl.bind("SUPER + E", hl.dsp.exec_cmd("kitty -e yazi"))

--- Window management -------------------------------------------------------

hl.bind("SUPER + C", hl.dsp.window.close())
hl.bind("SUPER + F", hl.dsp.window.fullscreen())
hl.bind("SUPER + Z", hl.dsp.window.float())
hl.bind("SUPER + P", hl.dsp.window.pseudo())
hl.bind("SUPER + M", hl.dsp.exit())

-- Focus
hl.bind("SUPER + H", hl.dsp.focus({ direction = "left" }))
hl.bind("SUPER + L", hl.dsp.focus({ direction = "right" }))
hl.bind("SUPER + K", hl.dsp.focus({ direction = "up" }))
hl.bind("SUPER + J", hl.dsp.focus({ direction = "down" }))

-- Move
hl.bind("SUPER + SHIFT + H", hl.dsp.window.move({ direction = "left" }))
hl.bind("SUPER + SHIFT + L", hl.dsp.window.move({ direction = "right" }))
hl.bind("SUPER + SHIFT + K", hl.dsp.window.move({ direction = "up" }))
hl.bind("SUPER + SHIFT + J", hl.dsp.window.move({ direction = "down" }))

-- Resize
hl.bind("SUPER + ALT + H", hl.dsp.window.resize({ x = -75, y = 0,   relative = true }), { repeating = true })
hl.bind("SUPER + ALT + L", hl.dsp.window.resize({ x = 75,  y = 0,   relative = true }), { repeating = true })
hl.bind("SUPER + ALT + K", hl.dsp.window.resize({ x = 0,   y = -75, relative = true }), { repeating = true })
hl.bind("SUPER + ALT + J", hl.dsp.window.resize({ x = 0,   y = 75,  relative = true }), { repeating = true })

-- Mouse
hl.bind("SUPER + mouse:272", hl.dsp.window.drag(),   { mouse = true })
hl.bind("SUPER + mouse:273", hl.dsp.window.resize(), { mouse = true })

--- Workspaces --------------------------------------------------------------

for key = 0, 9 do
    local workspace = (key == 0) and 10 or key
    hl.bind("SUPER + " .. key,           hl.dsp.focus({ workspace = workspace }))
    hl.bind("SUPER + SHIFT + " .. key,   hl.dsp.window.move({ workspace = workspace }))
end

hl.bind("SUPER + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind("SUPER + mouse_up",   hl.dsp.focus({ workspace = "e-1" }))

-- Scratchpad
hl.bind("SUPER + S",         hl.dsp.workspace.toggle_special("magic"))
hl.bind("SUPER + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }))

--- Noctalia ----------------------------------------------------------------

hl.bind("SUPER + R",      noctalia.dispatch("panel-toggle launcher"))
hl.bind("SUPER + V",      noctalia.dispatch("panel-toggle clipboard"))
hl.bind("SUPER + Escape", noctalia.dispatch("session lock"))

-- Type the clipboard into apps that refuse a normal paste. Moved off SUPER+V,
-- which it used to silently shadow.
hl.bind("SUPER + SHIFT + V",
    hl.dsp.exec_cmd("bash -c 'sleep 0.15 && ydotool type \"$(wl-paste --no-newline)\"'"))

--- Media and hardware keys -------------------------------------------------
-- Routed through Noctalia so its OSD reflects every change.

hl.bind("XF86AudioRaiseVolume",  noctalia.dispatch("volume-up"),        { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume",  noctalia.dispatch("volume-down"),      { locked = true, repeating = true })
hl.bind("XF86AudioMute",         noctalia.dispatch("volume-mute"),      { locked = true })
hl.bind("XF86AudioMicMute",      noctalia.dispatch("mic-mute"),         { locked = true })
hl.bind("XF86MonBrightnessUp",   noctalia.dispatch("brightness-up"),    { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", noctalia.dispatch("brightness-down"),  { locked = true, repeating = true })

hl.bind("XF86AudioPlay",  noctalia.dispatch("media toggle"), { locked = true })
hl.bind("XF86AudioPause", noctalia.dispatch("media toggle"), { locked = true })

-- Tap to change track, hold to seek. The hold behaviour has no IPC equivalent,
-- so it stays in a script.
hl.bind("XF86AudioNext", hl.dsp.exec_cmd(SCRIPTS .. "media-key.sh next press"),  { locked = true })
hl.bind("XF86AudioNext", hl.dsp.exec_cmd(SCRIPTS .. "media-key.sh next release"), { locked = true, release = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd(SCRIPTS .. "media-key.sh prev press"),  { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd(SCRIPTS .. "media-key.sh prev release"), { locked = true, release = true })

--- Screenshots -------------------------------------------------------------
-- Save+copy is Noctalia's, governed by [shell.screenshot] in noctalia/shell.toml.
-- Annotation stays a script: pipe_to_command is a global policy, not per-call.

hl.bind("Print",         noctalia.dispatch("screenshot-region"))
hl.bind("SHIFT + Print", hl.dsp.exec_cmd(SCRIPTS .. "screenshot-edit.sh"))

--- Displays ----------------------------------------------------------------

hl.bind("SUPER + F10", hl.dsp.exec_cmd(SCRIPTS .. "monitor-toggle.sh"))

-- Lid. The panel spec comes from the host module, so it is declared once.
hl.bind("switch:on:Lid Switch",  function() monitors.set_internal(false) end, { locked = true })
hl.bind("switch:off:Lid Switch", function() monitors.set_internal(true) end,  { locked = true })
EOF
```

The twenty workspace binds become a loop emitting the identical twenty. `hl.bind` receives literal strings throughout, per the wiki.

- [ ] **Step 3: Wire it in and remove the inlined binds**

In `~/.config/hypr/hyprland.lua`, add after `require("conf/input")`:

```lua
require("conf/binds")
```

Then delete the entire inlined binds block from `hyprland.lua` — from the `local mainMod = "SUPER"` line through the `SUPER + F10` monitor-toggle bind, including the now-unused `terminal`, `fileManager`, `menu` and `ipc` locals (D8).

- [ ] **Step 4: Syntax-check and reload**

```bash
cd ~/.config/hypr
find . -name '*.lua' -not -path './theme/*' -print0 | xargs -0 -n1 luac -p && echo "ALL LUA OK"
hyprctl reload && hyprctl configerrors
```

Expected: `ALL LUA OK`, no config errors.

- [ ] **Step 5: Verify the bind count and the conflict fix**

```bash
hyprctl binds | grep -c '^bind'
echo "--- SUPER+V occurrences (must be exactly 1) ---"
hyprctl binds | grep -B2 -A6 'key: V' | grep -c 'key: V'
echo "--- no v4 IPC form anywhere ---"
grep -rn "qs -c noctalia-shell" ~/.config/hypr && echo "FOUND - FIX IT" || echo "CLEAN"
```

Expected: the bind count is close to the pre-change 66 (it drops by one, because the two `SUPER + V` entries become `SUPER + V` and `SUPER + SHIFT + V`); exactly one bind on `V` with the SUPER-only modmask; and `CLEAN` for the v4 IPC grep.

- [ ] **Step 6: Verify the fixed binds by hand**

Press each and confirm:

| Key | Expected |
|-----|----------|
| `SUPER + V` | Noctalia clipboard panel opens (was unreachable) |
| `SUPER + SHIFT + V` | clipboard contents typed into the focused window |
| `SUPER + E` | kitty opens running yazi (was a dead `alacritty` call) |
| `SUPER + R` | Noctalia launcher opens |
| `XF86AudioRaiseVolume` | volume rises **and** the Noctalia OSD appears |

- [ ] **Step 7: Commit**

```bash
cd ~/.config
git add hypr/lib/noctalia.lua hypr/conf/binds.lua hypr/hyprland.lua
git commit -m "refactor(hypr): extract binds, move to Noctalia v5 IPC

All Noctalia calls now route through lib/noctalia.lua, so the CLI form is one
line to change. Binds use the wiki's literal string form and the workspace
binds become a loop.

Fixes two live bugs: SUPER+V was bound twice so the clipboard panel was
unreachable (ydotool paste moves to SUPER+SHIFT+V), and SUPER+E launched
alacritty, which is not installed. Volume/brightness route through Noctalia
so its OSD reflects the change. Lid binds take the panel spec from the host
module instead of hardcoding it."
```

---

## Task 8: Autostart cutover to v5

The switch. Noctalia v5 becomes the shell that starts with the session, and the last inlined block leaves `hyprland.lua`.

**Files:**
- Create: `hypr/conf/autostart.lua`
- Modify: `hypr/hyprland.lua`

**Interfaces:**
- Consumes: `require("lib/noctalia")` (`.bin`).
- Produces: nothing importable. After this task `hyprland.lua` contains only `require()` calls.

- [ ] **Step 1: Write `conf/autostart.lua`**

```bash
cat > ~/.config/hypr/conf/autostart.lua <<'EOF'
---@module 'hl'
-- Session startup.
-- https://wiki.hypr.land/Configuring/Basics/Autostart/

local noctalia = require("lib/noctalia")

hl.on("hyprland.start", function()
    -- GTK apps read the cursor theme from gsettings, not the env vars in
    -- conf/env.lua, so it has to be set for both.
    hl.exec_cmd("gsettings set org.gnome.desktop.interface cursor-theme 'BreezeX-RosePine-Linux'")
    hl.exec_cmd(noctalia.bin)
end)
EOF
```

`hl.exec_cmd` spawns asynchronously, so no `--daemon` and no `& disown` are needed.

- [ ] **Step 2: Reduce `hyprland.lua` to its final form**

```bash
cat > ~/.config/hypr/hyprland.lua <<'EOF'
---@module 'hl'
-- Hyprland entry point.
--
-- Each require() runs in its own Lua scope, so an error in one module does not
-- abort the others. Order matters: outputs and appearance before the rules and
-- binds that reference them.
-- https://wiki.hypr.land/Configuring/Start/#using-multiple-configuration-files

require("conf/env")
require("lib/monitors").apply()

require("conf/look")
require("conf/input")

require("conf/rules")
require("conf/binds")
require("conf/autostart")
EOF
```

- [ ] **Step 3: Verify the entry point is nothing but wiring**

```bash
cd ~/.config/hypr
wc -l hyprland.lua
grep -cE '^\s*(hl\.|local )' hyprland.lua
```

Expected: about 17 lines, and `0` — no `hl.*` calls and no locals survive in the entry point.

- [ ] **Step 4: Syntax-check and reload**

```bash
cd ~/.config/hypr
find . -name '*.lua' -not -path './theme/*' -print0 | xargs -0 -n1 luac -p && echo "ALL LUA OK"
hyprctl reload && hyprctl configerrors
```

Expected: `ALL LUA OK`, no errors.

- [ ] **Step 5: Cut the running shell over to v5**

```bash
pkill -f 'qs -c noctalia-shell' || true
noctalia &
sleep 3
noctalia msg status
```

Expected: `status` prints JSON. The v5 bar appears. If the first launch opens the setup wizard, complete or dismiss it — Task 10 re-declares the layout as TOML regardless.

- [ ] **Step 6: Verify a full session restart**

Log out and back in. This is the real test — `hl.on("hyprland.start", ...)` only fires on a genuine start, never on `hyprctl reload`.

```bash
pgrep -af noctalia | head -3
hyprctl configerrors
noctalia msg status
```

Expected: exactly one `noctalia` process, started by Hyprland; no config errors; IPC answers.

- [ ] **Step 7: Commit**

```bash
cd ~/.config
git add hypr/conf/autostart.lua hypr/hyprland.lua
git commit -m "feat(hypr): autostart Noctalia v5, reduce entry point to requires

hyprland.lua is now nothing but the ordered require() manifest; the session
starts the v5 binary instead of 'qs -c noctalia-shell'."
```

---

## Task 9: Script modernisation

Brings the two remaining scripts up to the same standard as the config: strict mode, kebab-case names matching the binds, per-user runtime paths instead of shared `/tmp` (D14), and Noctalia IPC for the track-change action.

**Files:**
- Create: `hypr/scripts/media-key.sh`, `hypr/scripts/screenshot-edit.sh`
- Delete: `hypr/scripts/media_key.sh`, `hypr/scripts/screenshot.sh`

**Interfaces:**
- Consumes: the paths already referenced by `conf/binds.lua` — `media-key.sh <next|prev> <press|release>` and `screenshot-edit.sh` with no arguments.
- Produces: no importable interface.

- [ ] **Step 1: Write `media-key.sh`**

```bash
cat > ~/.config/hypr/scripts/media-key.sh <<'EOF'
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
        sleep 0.4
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
EOF
chmod +x ~/.config/hypr/scripts/media-key.sh
rm -f ~/.config/hypr/scripts/media_key.sh
```

The original used `touch` on a `_down` marker and bare `playerctl` calls; this adds strict mode, argument validation, named constants for the three magic numbers, and tolerates `playerctl` failing when no player is running.

- [ ] **Step 2: Write `screenshot-edit.sh`**

```bash
cat > ~/.config/hypr/scripts/screenshot-edit.sh <<'EOF'
#!/usr/bin/env bash
# Region screenshot straight into swappy for annotation.
#
# The save-and-copy path is Noctalia's (`noctalia msg screenshot-region`,
# governed by [shell.screenshot] in ~/.config/noctalia/shell.toml). Noctalia's
# pipe_to_command is a single global policy rather than a per-call option, so
# the annotate path stays here.
set -euo pipefail

region="$(slurp)" || exit 0   # empty selection or Escape: nothing to do
grim -g "$region" - | swappy -f -
EOF
chmod +x ~/.config/hypr/scripts/screenshot-edit.sh
rm -f ~/.config/hypr/scripts/screenshot.sh
```

Cancelling `slurp` now exits cleanly instead of piping an empty region into `grim`.

- [ ] **Step 3: Lint**

```bash
shellcheck ~/.config/hypr/scripts/*.sh && echo "SHELLCHECK CLEAN"
```

Expected: `SHELLCHECK CLEAN`.

- [ ] **Step 4: Test the media key behaviour**

Start any MPRIS player, then:

```bash
# Tap: should change track
~/.config/hypr/scripts/media-key.sh next press
~/.config/hypr/scripts/media-key.sh next release
playerctl metadata --format '{{title}}'

# Hold: should seek, not change track
~/.config/hypr/scripts/media-key.sh next press
sleep 1
~/.config/hypr/scripts/media-key.sh next release
playerctl position
```

Expected: the tap advances the track and Noctalia's media widget updates; the hold leaves the track alone and moves the position forward by roughly 30 seconds (six seek steps).

- [ ] **Step 5: Test the screenshot paths**

Press `Print`, drag a region: the capture is saved to `~/Pictures/Screenshots` and copied to the clipboard. Press `SHIFT + Print`, drag a region: swappy opens with the capture. Press `SHIFT + Print` and hit Escape: nothing happens, no error.

```bash
ls -t ~/Pictures/Screenshots | head -3
```

Expected: the new capture is listed with Noctalia's `screenshot_%Y%m%d_%H%M%S.png` naming.

- [ ] **Step 6: Verify no stale references**

```bash
grep -rn "media_key\|monitor_toggle\|screenshot\.sh" ~/.config/hypr --include='*.lua' \
  && echo "STALE REFERENCE - FIX IT" || echo "CLEAN"
```

Expected: `CLEAN`.

- [ ] **Step 7: Commit**

```bash
cd ~/.config
git add hypr/scripts
git add -u hypr/scripts
git commit -m "refactor(hypr): modernise scripts

Renames to kebab-case to match the binds. Adds strict mode, argument
validation and named constants. Media-key state moves from shared /tmp to
XDG_RUNTIME_DIR, and track changes route through Noctalia so its media widget
stays in sync. screenshot.sh splits: save+copy is now Noctalia's, and the
annotate path exits cleanly when the selection is cancelled."
```

---

## Task 10: Declarative Noctalia layout

Re-declares the bar, hooks and plugins as tracked TOML, which is the maintainability payoff of the v5 migration — the shell layout becomes a dotfile instead of a 22 KB GUI-written JSON blob.

**Files:**
- Create: `noctalia/bar.toml`, `noctalia/hooks.toml`, `noctalia/plugins.toml`

**Interfaces:**
- Consumes: `noctalia/config.toml` (these autoload alongside it).
- Produces: no code interface.

- [ ] **Step 1: Write the bar layout**

```bash
cat > ~/.config/noctalia/bar.toml <<'EOF'
[bar]
order = ["default"]

[bar.default]
position      = "top"
enabled       = true
thickness     = 34
reserve_space = true
radius        = 12

start  = ["launcher", "workspaces", "active-window"]
center = ["clock"]
end    = ["media", "tray", "notifications", "clipboard", "network",
          "bluetooth", "volume", "brightness", "battery",
          "control-center", "session"]

# The laptop panel is 2.8K at 1.5x; nudge the bar up slightly so it matches
# the desk monitors optically.
[bar.default.monitor.edp1]
match     = "eDP-1"
thickness = 30
EOF
```

- [ ] **Step 2: Reconcile the widget list with what v5 actually ships**

```bash
noctalia msg config-reload
noctalia msg status
```

Then open **Settings → Bar** and confirm every id in `start`/`center`/`end` resolved to a widget. Any id v5 does not recognise fails loudly on reload — remove it from the TOML rather than leaving it. The list above is drawn from the v5 bar documentation's widget catalogue; `battery` is only meaningful on the laptop but is harmless on the desktop, where it renders nothing.

- [ ] **Step 3: Write the hooks**

```bash
cat > ~/.config/noctalia/hooks.toml <<'EOF'
[hooks]
# Pause playback on lock, and wake the displays on unlock. Hyprland's own
# dpms state and Noctalia's lock are independent, so this bridges them.
session_locked = [
  "playerctl pause",
]

session_unlocked = [
  "noctalia msg dpms-on",
]
EOF
```

- [ ] **Step 4: Write the plugin configuration**

```bash
cat > ~/.config/noctalia/plugins.toml <<'EOF'
[plugins]
# v5 plugins are Luau + plugin.toml, a different runtime from the v4 QML
# plugins (arch-updater, ip-monitor) this setup used. Neither is in the
# official v5 source; check the community source before re-adding an id here.
enabled     = []
auto_update = "official"

[[plugins.source]]
name     = "official"
kind     = "git"
location = "https://github.com/noctalia-dev/official-plugins"
enabled  = true

[[plugins.source]]
name     = "community"
kind     = "git"
location = "https://github.com/noctalia-dev/community-plugins"
enabled  = true
EOF
```

- [ ] **Step 5: Look for v5 replacements for the two lost plugins**

```bash
noctalia msg plugins update community
noctalia msg plugins list | grep -iE 'arch|update|ip|network'
```

If an Arch-updates plugin or an external-IP plugin exists, add its fully-qualified id (`<author>/<plugin>`) to `enabled` in `plugins.toml` and re-run `noctalia msg config-reload`. If neither exists, leave `enabled = []` — the comment in the file records why. Do not attempt to port the v4 QML plugins; that is out of scope per the spec.

- [ ] **Step 6: Validate and reload**

```bash
noctalia config validate
noctalia msg config-reload
noctalia msg status
```

Expected: validation clean, the bar re-renders with the declared widget order.

- [ ] **Step 7: Confirm the config layer is actually winning**

```bash
ls -la ~/.local/state/noctalia/settings.toml 2>/dev/null || echo "no GUI overrides yet"
```

If `settings.toml` exists and a value you set in `bar.toml` is not taking effect, the GUI wrote an override — it loads last and wins. Remove the conflicting key from `settings.toml`, not from the tracked TOML.

- [ ] **Step 8: Commit**

```bash
cd ~/.config
git add noctalia/bar.toml noctalia/hooks.toml noctalia/plugins.toml
git commit -m "feat(noctalia): declare bar, hooks and plugin sources as TOML

The shell layout becomes a tracked dotfile instead of GUI-written JSON.
Records why the two v4 QML plugins are not carried over: v5 plugins are Luau
with a plugin.toml manifest, a different runtime entirely."
```

---

## Task 11: The install script

One idempotent script that takes a bare Arch machine to this session. Works whether the repo *is* `~/.config` or is cloned elsewhere.

**Files:**
- Create: `install.sh`

**Interfaces:**
- Consumes: the repo tree produced by Tasks 1–10.
- Produces: an executable `~/.config/install.sh`. No code interface.

- [ ] **Step 1: Write the script**

```bash
cat > ~/.config/install.sh <<'INSTALLER'
#!/usr/bin/env bash
# Provision this Hyprland + Noctalia setup on an Arch machine.
#
#   ./install.sh            install everything
#   ./install.sh --check    report what would change, touch nothing
#
# Idempotent: safe to re-run after a pull. Never runs as root; escalates with
# sudo only for pacman.
set -euo pipefail

readonly REPO_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
readonly CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
readonly STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"

# Directories this repo owns and links into place when it lives elsewhere.
readonly MANAGED_DIRS=(hypr noctalia kitty yazi atuin nvim MangoHud)

# Everything the config actually calls. All in official repos - no AUR helper.
readonly PACKAGES=(
    hyprland                     # compositor
    noctalia                     # shell (v5)
    xdg-desktop-portal-hyprland  # screen sharing, file pickers
    hyprpolkitagent              # auth prompts
    qt6-wayland                  # Qt apps under Wayland
    kitty                        # terminal, SUPER+Q and SUPER+E
    yazi                         # file manager, SUPER+E
    grim slurp swappy            # screenshot-edit.sh
    wl-clipboard                 # SUPER+SHIFT+V paste
    ydotool                      # SUPER+SHIFT+V typing
    playerctl                    # media-key.sh seeking
    brightnessctl                # brightness fallback
    libnotify                    # notify-send, monitor-toggle.sh
    lua shellcheck               # config validation
)

CHECK_ONLY=0
[[ "${1:-}" == "--check" ]] && CHECK_ONLY=1

log()  { printf '\033[1;34m::\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m!!\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mxx\033[0m %s\n' "$*" >&2; exit 1; }

run() {
    if (( CHECK_ONLY )); then
        printf '   would run: %s\n' "$*"
    else
        "$@"
    fi
}

#--- Preflight --------------------------------------------------------------

preflight() {
    [[ $EUID -ne 0 ]] || die "do not run as root; sudo is used only for pacman"
    command -v pacman >/dev/null || die "this installer is Arch-only (no pacman found)"
    log "host: $(uname -n), repo: $REPO_DIR"
}

#--- Packages ---------------------------------------------------------------

install_packages() {
    local missing=()
    local pkg
    for pkg in "${PACKAGES[@]}"; do
        pacman -Qq "$pkg" >/dev/null 2>&1 || missing+=("$pkg")
    done

    if (( ${#missing[@]} == 0 )); then
        log "all ${#PACKAGES[@]} packages already installed"
        return
    fi

    log "installing ${#missing[@]} missing package(s): ${missing[*]}"
    run sudo pacman -S --needed --noconfirm "${missing[@]}"
}

#--- Config linking ---------------------------------------------------------

link_configs() {
    if [[ "$REPO_DIR" == "$CONFIG_HOME" ]]; then
        log "repo is \$XDG_CONFIG_HOME; nothing to link"
        return
    fi

    log "linking managed directories into $CONFIG_HOME"
    local dir source target
    for dir in "${MANAGED_DIRS[@]}"; do
        source="$REPO_DIR/$dir"
        target="$CONFIG_HOME/$dir"

        [[ -d "$source" ]] || continue

        if [[ -L "$target" && "$(readlink -f "$target")" == "$source" ]]; then
            continue                              # already correct
        fi

        if [[ -e "$target" && ! -L "$target" ]]; then
            warn "backing up existing $target -> $target.bak"
            run mv "$target" "$target.bak"
        fi

        run mkdir -p "$CONFIG_HOME"
        run ln -sfn "$source" "$target"
        log "  linked $dir"
    done
}

#--- Host monitor profile ---------------------------------------------------

setup_host() {
    local host hosts_dir host_file
    host="$(uname -n)"
    hosts_dir="$CONFIG_HOME/hypr/hosts"
    host_file="$hosts_dir/$host.lua"

    if [[ -f "$host_file" ]]; then
        log "host profile exists: hosts/$host.lua"
        return
    fi

    log "no host profile for '$host'; creating one that auto-detects outputs"
    log "  edit $host_file once you know this machine's connectors:"
    hyprctl monitors all 2>/dev/null | grep -E '^Monitor|^\s+[0-9]+x[0-9]+' | head -20 \
        || log "  (Hyprland is not running; run 'hyprctl monitors all' inside a session)"

    run mkdir -p "$hosts_dir"
    if (( ! CHECK_ONLY )); then
        cat > "$host_file" <<EOF
-- Monitor profiles for $host.
-- Generated by install.sh. Replace the auto profile with real connectors:
-- run 'hyprctl monitors all' to list them.
return {
    default_profile = "auto",

    profiles = {
        auto = {
            { output = "", mode = "preferred", position = "auto", scale = "auto" },
        },
    },
}
EOF
    fi
}

#--- Runtime state ----------------------------------------------------------

setup_state() {
    log "preparing runtime directories"
    run mkdir -p "$STATE_HOME/hypr"
    run mkdir -p "$CONFIG_HOME/hypr/theme"
    run mkdir -p "$HOME/Pictures/Screenshots"

    # Seed the monitor profile from the host module's default.
    local state_file="$STATE_HOME/hypr/monitor-profile"
    if [[ ! -f "$state_file" ]]; then
        local default_profile
        default_profile="$(sed -n 's/.*default_profile *= *"\([^"]*\)".*/\1/p' \
            "$CONFIG_HOME/hypr/hosts/$(uname -n).lua" 2>/dev/null | head -1)"
        default_profile="${default_profile:-auto}"
        log "seeding monitor profile: $default_profile"
        (( CHECK_ONLY )) || printf '%s\n' "$default_profile" > "$state_file"
    fi
}

#--- Services ---------------------------------------------------------------

enable_services() {
    # ydotool needs its daemon for SUPER+SHIFT+V.
    if systemctl --user list-unit-files ydotool.service >/dev/null 2>&1; then
        log "enabling ydotool user service"
        run systemctl --user enable --now ydotool.service
    else
        warn "no ydotool user unit found; SUPER+SHIFT+V paste may not work"
    fi
}

#--- Theme ------------------------------------------------------------------

render_theme() {
    if ! command -v noctalia >/dev/null; then
        warn "noctalia not on PATH; skipping theme render"
        return
    fi

    log "rendering the Hyprland color template"
    if noctalia msg status >/dev/null 2>&1; then
        run noctalia msg templates-apply
    else
        warn "Noctalia is not running; colors render on first launch"
    fi
}

#--- Verification -----------------------------------------------------------

verify() {
    local failures=0

    log "validating Lua"
    local file
    while IFS= read -r -d '' file; do
        if ! luac -p "$file" >/dev/null 2>&1; then
            warn "  invalid Lua: $file"
            failures=$(( failures + 1 ))
        fi
    done < <(find "$CONFIG_HOME/hypr" -name '*.lua' -not -path '*/theme/*' -print0)

    log "validating shell scripts"
    while IFS= read -r -d '' file; do
        if ! shellcheck "$file" >/dev/null 2>&1; then
            warn "  shellcheck failed: $file"
            failures=$(( failures + 1 ))
        fi
    done < <(find "$CONFIG_HOME/hypr/scripts" -name '*.sh' -print0)

    log "validating Noctalia config"
    if command -v noctalia >/dev/null && ! noctalia config validate >/dev/null 2>&1; then
        warn "  noctalia config validate reported problems"
        failures=$(( failures + 1 ))
    fi

    if hyprctl version >/dev/null 2>&1; then
        log "reloading Hyprland"
        run hyprctl reload
        local errors
        errors="$(hyprctl configerrors 2>/dev/null)"
        if [[ -n "$errors" ]]; then
            warn "  config errors: $errors"
            failures=$(( failures + 1 ))
        fi
    fi

    if (( failures )); then
        die "$failures verification failure(s)"
    fi
    log "all checks passed"
}

#--- Main -------------------------------------------------------------------

main() {
    preflight
    install_packages
    link_configs
    setup_host
    setup_state
    enable_services
    render_theme
    verify

    log "done."
    if (( CHECK_ONLY )); then
        log "this was --check; nothing was modified"
    else
        log "log out and back in to start the session."
        log "note: noctalia-shell (v4) is left installed as a rollback path."
    fi
}

main "$@"
INSTALLER
chmod +x ~/.config/install.sh
```

- [ ] **Step 2: Lint**

```bash
shellcheck ~/.config/install.sh && echo "SHELLCHECK CLEAN"
```

Expected: `SHELLCHECK CLEAN`.

- [ ] **Step 3: Dry-run on this machine**

```bash
~/.config/install.sh --check
```

Expected: reports all packages present (the current machine already has them, plus the newly-added `noctalia`, `lua`, `shellcheck`), reports the repo is `$XDG_CONFIG_HOME` so nothing is linked, finds the existing host profile, and ends with `all checks passed` then `this was --check; nothing was modified`. Nothing on disk changes — confirm with `git status --short`.

- [ ] **Step 4: Run it for real on this machine**

```bash
~/.config/install.sh
git -C ~/.config status --short
```

Expected: `all checks passed` and `done.`. `git status` stays clean apart from `install.sh` itself — a second run of an idempotent installer must not modify tracked files.

- [ ] **Step 5: Verify idempotency**

```bash
~/.config/install.sh > /tmp/claude-1000/-home-felix--config/ec5540b4-5487-49e4-92bb-e5f95b89fb8f/scratchpad/install-run1.txt 2>&1
~/.config/install.sh > /tmp/claude-1000/-home-felix--config/ec5540b4-5487-49e4-92bb-e5f95b89fb8f/scratchpad/install-run2.txt 2>&1
diff /tmp/claude-1000/-home-felix--config/ec5540b4-5487-49e4-92bb-e5f95b89fb8f/scratchpad/install-run1.txt \
     /tmp/claude-1000/-home-felix--config/ec5540b4-5487-49e4-92bb-e5f95b89fb8f/scratchpad/install-run2.txt \
  && echo "IDEMPOTENT"
```

Expected: `IDEMPOTENT`.

- [ ] **Step 6: Verify the clone-elsewhere path**

This exercises `link_configs`, which the same-machine run skips:

```bash
git clone ~/.config /tmp/claude-1000/-home-felix--config/ec5540b4-5487-49e4-92bb-e5f95b89fb8f/scratchpad/dotfiles-clone
XDG_CONFIG_HOME=/tmp/claude-1000/-home-felix--config/ec5540b4-5487-49e4-92bb-e5f95b89fb8f/scratchpad/fake-config \
  /tmp/claude-1000/-home-felix--config/ec5540b4-5487-49e4-92bb-e5f95b89fb8f/scratchpad/dotfiles-clone/install.sh --check
```

Expected: the output now includes `linking managed directories`, with a `would run: ln -sfn ...` line per managed directory. `--check` means no symlink is actually created.

- [ ] **Step 7: Commit**

```bash
cd ~/.config
git add install.sh
git commit -m "feat: add one-shot Arch installer for the Hyprland + Noctalia setup

Idempotent, --check dry-run mode, never runs as root. Installs the packages
the config actually calls, links managed dirs when the repo lives outside
XDG_CONFIG_HOME, bootstraps a host monitor profile on unknown machines, seeds
runtime state, and verifies with luac, shellcheck and hyprctl configerrors."
```

---

## Task 12: Documentation, final verification, and v4 decommission

Documents the structure for the next person to open the repo, runs the full verification sweep, and puts the v4 removal in the user's hands rather than doing it automatically.

**Files:**
- Create: `hypr/README.md`

**Interfaces:**
- Consumes: everything above.
- Produces: no code interface.

- [ ] **Step 1: Write the config README**

```bash
cat > ~/.config/hypr/README.md <<'EOF'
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
   `{ internal?, default_profile, profiles }` — copy `hosts/default.lua`.
2. Run `../install.sh`.

`lib/monitors.lua` picks `hosts/<hostname>.lua`, falling back to
`hosts/default.lua`, and applies the profile named in
`$XDG_STATE_HOME/hypr/monitor-profile`.

## Colors

Noctalia owns the palette. On every theme change it renders
`~/.config/noctalia/templates/hyprland-colors.lua` into `theme/noctalia.lua`
and runs `hyprctl reload`. `lib/palette.lua` `dofile()`s that table —
`dofile`, not `require`, because `require` caches across reloads — and falls
back to a static dark palette if the file is missing or malformed.

To add a color: add the token to the template **and** to `FALLBACK` in
`lib/palette.lua`. Token names are in the Noctalia template reference.

## Keybinds

`SUPER` throughout. Notable:

| Key | Action |
|-----|--------|
| `SUPER + Q` / `E` | kitty / kitty running yazi |
| `SUPER + H/J/K/L` | focus; `+SHIFT` move, `+ALT` resize |
| `SUPER + R` / `V` | Noctalia launcher / clipboard |
| `SUPER + SHIFT + V` | type the clipboard (ydotool) |
| `SUPER + S` | scratchpad; `+SHIFT` move there |
| `SUPER + Escape` | lock |
| `SUPER + F10` | switch monitor profile |
| `Print` / `SHIFT + Print` | save+copy / annotate in swappy |

## Checks

```bash
find . -name '*.lua' -not -path './theme/*' -print0 | xargs -0 -n1 luac -p
shellcheck scripts/*.sh
hyprctl reload && hyprctl configerrors
noctalia config validate
```
EOF
```

- [ ] **Step 2: Run the full verification sweep**

```bash
cd ~/.config/hypr
echo "=== lua ==="
find . -name '*.lua' -not -path './theme/*' -print0 | xargs -0 -n1 luac -p && echo OK
echo "=== shell ==="
shellcheck scripts/*.sh ~/.config/install.sh && echo OK
echo "=== hyprland ==="
hyprctl reload && hyprctl configerrors && echo "no config errors"
echo "=== noctalia ==="
noctalia config validate && noctalia msg status >/dev/null && echo OK
echo "=== no v4 remnants in config ==="
grep -rn "qs -c noctalia-shell\|noctalia-colors\|hyprland\.conf" ~/.config/hypr ~/.config/noctalia \
  && echo "REMNANT FOUND" || echo CLEAN
echo "=== entry point is wiring only ==="
grep -cE '^\s*(hl\.|local )' hyprland.lua
```

Expected: `OK` at each stage, `no config errors`, `CLEAN`, and `0` for the last check.

- [ ] **Step 3: Confirm the defect list is closed**

Walk the spec's defect table and confirm each is resolved:

```bash
cd ~/.config
wc -l hypr/hyprland.lua                                    # D1: ~17, was 656
ls hypr/conf hypr/lib                                      # D2: modules exist
grep -c "io.open" hypr/lib/palette.lua                     # D3: 0 - no manual parsing
test ! -e hypr/hyprland.conf && echo "D4 ok"
test ! -e hypr/noctalia && echo "D5 ok"
hyprctl binds | grep -c 'key: V'                           # D6: 1
grep -c alacritty hypr/conf/binds.lua                      # D7: 0
grep -cE 'local (terminal|fileManager|menu|ipc) ' hypr/conf/binds.lua  # D8: 0
grep -c "epic-mouse" hypr/conf/input.lua                   # D9: 0
grep -c "hl.monitor" hypr/scripts/monitor-toggle.sh        # D10: 0
grep -c "2880x1800" hypr/conf/binds.lua                    # D11: 0
git ls-files hypr | grep -c monitor_state                  # D12: 0
test ! -e hypr/.venv && echo "D13 ok"
grep -c '"/tmp/' hypr/scripts/media-key.sh                 # D14: 0
hyprctl layerrules | grep -c 'bar-\|window-switcher'       # D15: >=1
```

Any non-matching result is a task that did not land — fix it before committing.

- [ ] **Step 4: Verify a cold boot**

Reboot. This is the only test that exercises the real startup path end to end.

```bash
hyprctl configerrors
pgrep -af noctalia | head -3
hyprctl monitors -j | grep '"name"'
noctalia msg status
```

Expected: no errors, one `noctalia` process, the right monitors for this host, IPC responding.

- [ ] **Step 5: Commit the docs**

```bash
cd ~/.config
git add hypr/README.md docs/
git commit -m "docs: describe the Hyprland module layout and color pipeline

Adds hypr/README.md covering the module split, adding a machine, how the
Noctalia colour pipeline works, and the verification commands. Tracks the
spec and implementation plan."
```

- [ ] **Step 6: Hand the v4 decommission to the user**

Do **not** run this automatically. Present it and let the user decide:

```bash
# Only after the v5 session has been used for a few days without issue.
sudo pacman -Rns noctalia-shell noctalia-qs
rm -f ~/.config/noctalia/settings.json          # v4 GUI settings, unused by v5
rm -rf ~/.config/noctalia/plugins ~/.config/noctalia/plugins.json  # v4 QML plugins
rm -rf ~/.config/quickshell
```

Removing these is the point of no return for the rollback path, so it stays a
deliberate manual step. `noctalia-qs` is required by `noctalia-shell` only, so
both come out together.

- [ ] **Step 7: Tag the finished state**

```bash
cd ~/.config
git tag -a hyprland-noctalia-v5 -m "Hyprland modular Lua config + Noctalia v5 integration"
git log --oneline pre-restructure..HEAD
```

Expected: 12 commits, one per task.

---

## Verification Summary

| Check | Command | Expected |
|-------|---------|----------|
| Lua syntax | `find hypr -name '*.lua' -not -path '*/theme/*' -print0 \| xargs -0 -n1 luac -p` | silent |
| Shell lint | `shellcheck hypr/scripts/*.sh install.sh` | silent |
| Compositor | `hyprctl reload && hyprctl configerrors` | `ok`, then empty |
| Noctalia config | `noctalia config validate` | no errors |
| Noctalia IPC | `noctalia msg status` | JSON |
| No v4 remnants | `grep -rn 'qs -c noctalia-shell' hypr noctalia` | no match |
| Installer | `./install.sh --check` | `all checks passed` |
| Entry point | `grep -cE '^\s*(hl\.\|local )' hypr/hyprland.lua` | `0` |

## Risks

| Risk | Mitigation |
|------|------------|
| v5 is beta; APIs may change before stable | v4 stays installed until Task 12 Step 6; `pre-restructure` tag reverts the config |
| `arch-updater` / `ip-monitor` have no v5 equivalent | Task 10 Step 5 checks the community source; if absent, `enabled = []` with the reason in a comment |
| Built-in template ids differ from v4's | Task 5 Step 3 reads them from `noctalia theme --list-templates` rather than assuming |
| Bar widget ids may not all exist in v5 | Task 10 Step 2 reconciles against a live reload, which fails loudly on an unknown id |
| A theme write races a reload | `lib/palette.lua` falls back per key; tested explicitly in Task 5 Step 8 |
