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
