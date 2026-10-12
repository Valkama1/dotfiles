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
