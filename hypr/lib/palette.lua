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
