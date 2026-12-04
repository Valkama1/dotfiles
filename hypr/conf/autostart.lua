---@module 'hl'
-- Session startup.
-- https://wiki.hypr.land/Configuring/Basics/Autostart/

local noctalia = require("lib/noctalia")

hl.on("hyprland.start", function()
    -- GTK apps read the cursor theme from gsettings, not the env vars in
    -- conf/env.lua, so it has to be set for both.
    hl.exec_cmd("gsettings set org.gnome.desktop.interface cursor-theme 'BreezeX-RosePine-Linux'")
    hl.exec_cmd(noctalia.bin)
    -- Jellyfin cast target "archer (mpv)" is NOT started here any more (2026-11-30):
    -- systemd user unit jellyfin-mpv-shim.service starts it once Noctalia's tray is up
    -- (otherwise it ignores start_minimized and opens its window) and restarts it on
    -- failure. Starting it here too would run a second instance.
end)
