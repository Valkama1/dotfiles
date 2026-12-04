---@module 'hl'
-- Appearance: layout geometry, decoration, animations, layout behaviour.
-- https://wiki.hypr.land/Configuring/Basics/Variables/

local palette = require("lib/palette")

local c_primary   = palette.primary
local c_secondary = palette.secondary
local c_surface   = palette.surface
local c_error     = palette.error

hl.config({
    general = {
        gaps_in                 = 3,
        gaps_out                = 6,
        border_size             = 2,
        ["col.active_border"]   = c_primary,
        ["col.inactive_border"] = c_surface,
    },

    group = {
        ["col.border_active"]          = c_secondary,
        ["col.border_inactive"]        = c_surface,
        ["col.border_locked_active"]   = c_error,
        ["col.border_locked_inactive"] = c_surface,

        groupbar = {
            ["col.active"]          = c_secondary,
            ["col.inactive"]        = c_surface,
            ["col.locked_active"]   = c_error,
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

    -- Keep a split the way SUPER+Y (togglesplit) left it; without this dwindle
    -- re-picks side/top from the aspect ratio and undoes the toggle.
    dwindle = {
        preserve_split = true,
    },

    misc = {
        -- Noctalia owns the wallpaper: never show the default one or the logo.
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,

        -- A window asking for focus (Discord/Steam notification click) gets it.
        focus_on_activate = true,

        -- Wake outputs on input after idle turned them off.
        key_press_enables_dpms  = true,
        mouse_move_enables_dpms = true,

        -- No vrr here: lib/monitors.lua owns misc:vrr per monitor profile, and
        -- this module is require()d after it -- setting vrr here would clobber
        -- the profile's choice.
    },

    cursor = {
        -- Never auto-hide the pointer (0 = off; was 3 s for the tv profile).
        inactive_timeout = 0,
    },

    ecosystem = {
        -- No changelog popup after Hyprland upgrades.
        no_update_news = true,
    },

    -- Let a fullscreen game's buffer go straight to the display plane instead
    -- of through a compositor blit. Needs a genuinely fullscreen window
    -- (exclusive, not borderless) to engage.
    render = {
        direct_scanout = 1,

        -- HDR on demand: switch an output into HDR only while a fullscreen app
        -- presents HDR content, rather than running the desktop in HDR. The
        -- monitors opt out individually via supports_hdr in hosts/archer.lua.
        cm_auto_hdr = 1,

        -- Newer frame scheduler, lower input latency on fixed-refresh panels.
        -- Revert to false if anything stutters.
        new_render_scheduling = true,
    },

    -- XWayland has no per-output scaling, so by default Hyprland renders those
    -- clients at logical size and upscales -- 1080p stretched to 4K on the TV.
    -- Zero-scaling stops the upscale; each XWayland app must then scale itself
    -- (see STEAM_FORCE_DESKTOPUI_SCALING in lib/monitors.lua). Native Wayland
    -- clients are unaffected: they negotiate scale via wp_fractional_scale_v1.
    xwayland = {
        force_zero_scaling = true,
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
