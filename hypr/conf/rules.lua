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

-- Pinned windows (SUPER+SHIFT+P) get a thicker tertiary border so a window
-- that follows you across workspaces is easy to spot: full colour when
-- focused, half-transparent when not. border_color takes "active inactive".
local c_pinned     = require("lib/palette").tertiary
local c_pinned_dim = c_pinned:gsub("^rgb%((%x+)%)$", "rgba(%180)")
hl.window_rule({
    name         = "pinned-border",
    match        = { pin = true },
    border_color = c_pinned .. " " .. c_pinned_dim,
    border_size  = 4,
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
    float            = true,
    pin              = true,
    no_blur          = true,
    no_shadow        = true,
    no_anim          = true,
    border_size      = 0,
    rounding         = 0,
    opaque           = false,
    no_focus         = true,
    no_initial_focus = true,
    suppress_event   = "maximize",
})

-- Keep cs2 tiled so it cannot bury the overlay above it.
hl.window_rule({
    name  = "cs2-game-rules",
    match = { class = "^(cs2)$" },
    tile             = true,
    fullscreen_state = "0 0",
    suppress_event   = "fullscreen maximize activate activatefocus",
})

-- DP-2 froze on a stale frame twice (10-21, 10-27) with Minecraft fullscreen:
-- vrr = 2 tries to enable adaptive sync on fullscreen, DP-2 refuses ("No
-- Adaptive sync support for output"), and the fallback modeset lands while a
-- page-flip is pending, so the async commit never completes. Only a Hyprland
-- restart recovers. Keep VRR and auto-HDR away from the Minecraft window.
hl.window_rule({
    name  = "minecraft-no-vrr",
    match = { class = "^(com\\.mojang\\.minecraft|Minecraft.*)$" },
    no_vrr      = true,
    no_auto_hdr = true,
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
    float            = true,
    workspace        = 10,
    no_focus         = true,
    no_initial_focus = true,
})

-- scripts/movie.sh launches mpv with this app id: park it on its own named
-- workspace so it is the only (fullscreen) window there, whatever workspace
-- the preceding monitor-profile switch left active.
hl.window_rule({
    name  = "movie-mpv",
    match = { class = "^(mpv-movie)$" },
    workspace = "name:movie",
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

--- PartyDeck split-screen ---------------------------------------------------
-- PartyDeck runs each player in its own gamescope-kbm window; tile them flat
-- with no border/rounding/shadow so the halves read like console split-screen.
-- Stack them top/bottom with SUPER+Y (togglesplit) after launch.
hl.window_rule({
    name        = "partydeck-gamescope",
    match       = { class = "^gamescope-kbm$" },
    border_size = 0,
    rounding    = 0,
    no_shadow   = true,
})

--- Smart gaps --------------------------------------------------------------
-- No gaps or borders when a workspace holds a single tiled or fullscreen window.
-- Pinned windows are excluded: they count towards whichever workspace is shown,
-- and this rule (declared later) would otherwise strip their pinned border.

for _, workspace in ipairs({ "w[tv1]", "f[1]" }) do
    hl.workspace_rule({
        workspace = workspace,
        gaps_out  = 0,
        gaps_in   = 0,
    })

    hl.window_rule({
        name        = "smart-gaps-" .. workspace:gsub("[%[%]]", ""),
        match       = { workspace = workspace, pin = false },
        border_size = 0,
        rounding    = 0,
    })
end
