---@module 'hl'
-- Environment variables.
-- https://wiki.hypr.land/Configuring/Advanced-and-Cool/Environment-variables/

hl.env("XCURSOR_THEME", "BreezeX-RosePine-Linux")
hl.env("XCURSOR_SIZE", 30)

hl.env("HYPRCURSOR_THEME", "rose-pine-hyprcursor")
hl.env("HYPRCURSOR_SIZE", 30)

-- Mesa's on-disk shader cache defaults to 1 GiB, which large titles evict each
-- other out of and then recompile mid-frame. 12 GiB holds several at once.
hl.env("MESA_SHADER_CACHE_MAX_SIZE", "12G")
