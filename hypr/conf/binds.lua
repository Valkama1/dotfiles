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
-- Flip the focused split between side-by-side and stacked (dwindle), e.g. the
-- two PartyDeck BO2 windows -> top/bottom like console split-screen.
-- Not SUPER+T: kitty uses that for its see-through toggle (kitty.conf), and a
-- Hyprland bind would swallow the key before kitty sees it.
hl.bind("SUPER + Y", hl.dsp.layout("togglesplit"))

-- Pin: keep the window visible on every workspace. Hyprland only pins floating
-- windows, so a tiled one is floated first and re-tiled when unpinned.
local floated_for_pin = {}
hl.bind("SUPER + SHIFT + P", function()
    local window = hl.get_active_window()
    if not window then return end
    if window.pinned then
        hl.dispatch(hl.dsp.window.pin())
        if floated_for_pin[window.address] then
            hl.dispatch(hl.dsp.window.float())
            floated_for_pin[window.address] = nil
        end
    else
        if not window.floating then
            hl.dispatch(hl.dsp.window.float())
            floated_for_pin[window.address] = true
        end
        hl.dispatch(hl.dsp.window.pin())
    end
end)
hl.bind("SUPER + M", hl.dsp.exit())

-- Toggle gaps (inner + outer), borders and rounding. Snapshots the current
-- values on the way off, so look.lua stays the single source of truth; a
-- reload resets it.
local decor_saved
hl.bind("SUPER + B", function()
    if decor_saved then
        hl.config(decor_saved)
        decor_saved = nil
    else
        decor_saved = {
            general = {
                gaps_in     = hl.get_config("general.gaps_in"),
                gaps_out    = hl.get_config("general.gaps_out"),
                border_size = hl.get_config("general.border_size"),
            },
            decoration = {
                rounding = hl.get_config("decoration.rounding"),
            },
        }
        hl.config({
            general    = { gaps_in = 0, gaps_out = 0, border_size = 0 },
            decoration = { rounding = 0 },
        })
    end
end)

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
    hl.bind("SUPER + " .. key,         hl.dsp.focus({ workspace = workspace }))
    hl.bind("SUPER + SHIFT + " .. key, hl.dsp.window.move({ workspace = workspace }))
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

hl.bind("XF86AudioRaiseVolume",  noctalia.dispatch("volume-up"),       { locked = true, repeating = true })
hl.bind("XF86AudioLowerVolume",  noctalia.dispatch("volume-down"),     { locked = true, repeating = true })
hl.bind("XF86AudioMute",         noctalia.dispatch("volume-mute"),     { locked = true })
hl.bind("XF86AudioMicMute",      noctalia.dispatch("mic-mute"),        { locked = true })
hl.bind("XF86MonBrightnessUp",   noctalia.dispatch("brightness-up"),   { locked = true, repeating = true })
hl.bind("XF86MonBrightnessDown", noctalia.dispatch("brightness-down"), { locked = true, repeating = true })

hl.bind("XF86AudioPlay",  noctalia.dispatch("media toggle"), { locked = true })
hl.bind("XF86AudioPause", noctalia.dispatch("media toggle"), { locked = true })

-- Tap to change track, hold to seek. The hold behaviour has no IPC equivalent,
-- so it stays in a script.
hl.bind("XF86AudioNext", hl.dsp.exec_cmd(SCRIPTS .. "media-key.sh next press"),   { locked = true })
hl.bind("XF86AudioNext", hl.dsp.exec_cmd(SCRIPTS .. "media-key.sh next release"), { locked = true, release = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd(SCRIPTS .. "media-key.sh prev press"),   { locked = true })
hl.bind("XF86AudioPrev", hl.dsp.exec_cmd(SCRIPTS .. "media-key.sh prev release"), { locked = true, release = true })

--- Screenshots -------------------------------------------------------------
-- Both are Noctalia's, governed by [shell.screenshot] in noctalia/shell.toml.
-- SHIFT+Print opens the same region capture in Noctalia's annotation editor
-- (per-call --annotate, Noctalia 5.6+; replaced the grim|swappy script).

hl.bind("Print",         noctalia.dispatch("screenshot-region"))
hl.bind("SHIFT + Print", noctalia.dispatch("screenshot-region --annotate"))

--- wftrack ----------------------------------------------------------------
-- F12 = "read the reward screen now" (same as `wftrack trigger`). Writes to
-- wftrack's socket directly, so it works with whichever build is running and
-- is a silent no-op when wftrack is not. Non-consuming: the focused app (the
-- game, Steam's overlay) still receives F12.

hl.bind("F12", hl.dsp.exec_cmd(
    "python3 -c 'import os,socket; s=socket.socket(socket.AF_UNIX); "
    .. "s.connect(os.environ[\"XDG_RUNTIME_DIR\"]+\"/wftrack.sock\"); s.sendall(b\"trigger\\n\")'"),
    { non_consuming = true })

--- Displays ----------------------------------------------------------------

hl.bind("SUPER + F10", hl.dsp.exec_cmd(SCRIPTS .. "monitor-toggle.sh"))
-- TV with a 10-bit swapchain, for HDR games (movies use scripts/movie.sh).
-- SUPER+F10 from there goes back to the desk.
hl.bind("SUPER + SHIFT + F10", hl.dsp.exec_cmd(SCRIPTS .. "monitor-toggle.sh movie"))

-- OLED blackout: a solid-black screen shader on every output. Pixels go dark
-- but DPMS stays on, so nothing disconnects or reshuffles workspaces. Locked so
-- it also works over the lock screen; a reload clears it.
local blackout = false
hl.bind("SUPER + O", function()
    blackout = not blackout
    hl.config({ decoration = {
        screen_shader = blackout and (os.getenv("HOME") .. "/.config/hypr/shaders/blackout.frag") or "",
    } })
end, { locked = true })

-- Lid. The panel spec comes from the host module, so it is declared once.
hl.bind("switch:on:Lid Switch",  function() monitors.set_internal(false) end, { locked = true })
hl.bind("switch:off:Lid Switch", function() monitors.set_internal(true) end,  { locked = true })
