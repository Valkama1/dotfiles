-- Generic fallback profile, used by lib/monitors.lua on any machine that has
-- no hosts/<hostname>.lua of its own.
--
-- Deliberately connector-agnostic: an empty `output` is Hyprland's catch-all
-- rule, so every detected monitor lights up at its preferred mode. Machine
-- specific layouts belong in hosts/<hostname>.lua - see hosts/archer.lua.
return {
    default_profile = "auto",

    profiles = {
        auto = {
            { output = "", mode = "preferred", position = "auto", scale = "auto" },
        },
    },
}
