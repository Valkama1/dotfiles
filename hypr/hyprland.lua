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
