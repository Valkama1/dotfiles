---@module 'hl'
-- Host-aware monitor configuration.
--
-- Monitor specs live in hosts/<hostname>.lua (falling back to hosts/default.lua)
-- and are declared exactly once there. This module selects the active profile
-- and applies it; scripts/monitor-toggle.sh only writes the state file and
-- asks Hyprland to reload.

local M = {}

local HOSTS_DIR  = os.getenv("HOME") .. "/.config/hypr/hosts/"
local STATE_DIR  = (os.getenv("XDG_STATE_HOME") or (os.getenv("HOME") .. "/.local/state")) .. "/hypr"
local STATE_FILE = STATE_DIR .. "/monitor-profile"

-- Runs at config-load time, never inside a bind callback, so popen is safe here.
local function hostname()
    local handle = io.popen("uname -n")
    if not handle then
        return "default"
    end
    local name = handle:read("*l")
    handle:close()
    return (name and name ~= "") and name or "default"
end

local function load_host()
    local path = HOSTS_DIR .. hostname() .. ".lua"
    local probe = io.open(path, "r")
    if probe then
        probe:close()
    else
        path = HOSTS_DIR .. "default.lua"
    end

    local ok, host = pcall(dofile, path)
    if ok and type(host) == "table" and type(host.profiles) == "table" then
        return host
    end

    -- Last resort: let Hyprland auto-detect rather than leave the user blind.
    return {
        default_profile = "auto",
        profiles = {
            auto = { { output = "", mode = "preferred", position = "auto", scale = "auto" } },
        },
    }
end

M.host = load_host()

--- Name of the profile to use: the persisted choice if it is valid, else the
--- host default.
---@return string
function M.read_profile()
    local file = io.open(STATE_FILE, "r")
    if not file then
        return M.host.default_profile
    end

    local name = file:read("*l")
    file:close()
    name = name and name:gsub("%s+", "") or ""

    if name ~= "" and M.host.profiles[name] then
        return name
    end
    return M.host.default_profile
end

--- Apply a profile's monitor specs.
---@param name string|nil defaults to read_profile()
function M.apply(name)
    local profile = M.host.profiles[name or M.read_profile()]
    if not profile then
        return
    end

    -- Hyprland 0.56.2 has no per-monitor `vrr`: monitorv2 silently drops the
    -- key, leaving only the global misc:vrr. Profiles are mutually exclusive --
    -- each lights a disjoint set of outputs -- so a profile-level setting is
    -- equivalent to a per-monitor one. ipairs() below skips this string key.
    hl.config({ misc = { vrr = profile.vrr or 0 } })

    -- Steam's desktop UI is XWayland and scales only via its own env var. Set
    -- per profile: a fixed 2 would render it double-size on the desk monitors.
    -- Only affects processes started after the profile is applied.
    hl.env("STEAM_FORCE_DESKTOPUI_SCALING", tostring(profile.ui_scale or 1))

    -- Enable outputs before disabling any. Hyprland moves a disabled output's
    -- workspaces to another *enabled* one; disabling first (tv profile: DP-2,
    -- HDMI-A-2 off, then HDMI-A-1 on) left nowhere to go, and workspaces got
    -- stranded on a dark monitor.
    for _, spec in ipairs(profile) do
        if not spec.disabled then hl.monitor(spec) end
    end
    for _, spec in ipairs(profile) do
        if spec.disabled then hl.monitor(spec) end
    end
end

--- Enable or disable the host's built-in panel. No-op without an `internal` spec.
---@param enabled boolean
function M.set_internal(enabled)
    local internal = M.host.internal
    if not internal then
        return
    end
    if enabled then
        hl.monitor(internal)
        return
    end
    -- Lid closed: only go "docked" when another output is active. Undocked,
    -- logind suspends on lid close anyway, and the lid-open switch event can be
    -- missed across suspend - the panel would then stay off with no screen at
    -- all (arch-laptop, 12-04). get_monitors() lists active outputs only.
    for _, m in ipairs(hl.get_monitors()) do
        if m.name ~= internal.output then
            hl.monitor({ output = internal.output, disabled = true })
            return
        end
    end
end

return M
