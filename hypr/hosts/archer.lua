-- Monitor profiles for "archer" (the desktop).
-- Selected by ~/.config/hypr/lib/monitors.lua; switched by
-- ~/.config/hypr/scripts/monitor-toggle.sh (gaming <-> tv) and
-- ~/.config/hypr/scripts/movie.sh (tv -> movie -> tv around mpv).
local host = {
    default_profile = "gaming",

    profiles = {
        -- Desk: main 240Hz panel plus a portrait secondary above-left.
        gaming = {
            -- Adaptive sync for fullscreen windows only (2): engages in games,
            -- never on the desktop. MangoHud fps_limit 236 keeps DP-2 inside
            -- its VRR window. Set back to 0 if the panel flickers.
            -- 2026-12-01: 0. DP-2 reports vrrCapable: no, so vrr = 2 only made
            -- aquamarine retry and fail ("No Adaptive sync support", 672x in one
            -- session); those failed commits are part of the DP-2 freeze chain
            -- (memory: hyprland-dp2-freeze). Back to 2 only if hyprctl monitors
            -- shows vrrCapable: yes for DP-2 (monitor OSD Adaptive-Sync on).
            vrr = 0,
            ui_scale = 1,

            -- supports_hdr = -1: HDR is TV-only. Without it render:cm_auto_hdr
            -- would flip a desk panel into HDR whenever a fullscreen game asks
            -- for it, and HDMI-A-2's EDID does advertise HDR support.
            --
            -- DP-2 bitdepth is 8, NOT 10, on purpose. A 10-bit desktop swapchain
            -- plus direct scanout of an 8-bit (SDR) fullscreen game made the
            -- output flip XR30<->XR24 on every scanout engage/disengage, and
            -- each flip is a full DP modeset: the panel blanked ~3s, repeatedly
            -- (measured: 4 modesets in 30s with scanout on, 0 with it off).
            -- "HDR on demand" means an 8-bit desktop that cm_auto_hdr raises
            -- only while an HDR app is fullscreen -- not a permanent 10-bit one.
            { output = "DP-2",     mode = "2560x1440@240", position = "auto",   scale = "auto", bitdepth = 8, cm = "srgb", supports_hdr = 1 },
            { output = "HDMI-A-2", mode = "2560x1440@144", position = "0x-550", scale = 1, transform = 1, supports_hdr = -1 },
            { output = "HDMI-A-1", disabled = true },
        },

        -- Couch: TV only.
        tv = {
            -- Adaptive sync, fullscreen windows only. Applied by
            -- lib/monitors.lua as the global misc:vrr -- see the note there.
            -- The panel's VRR window is 40-120 Hz (per its EDID), so cap
            -- in-game FPS around 116 to stay inside it.
            vrr = 2,

            -- 4K at couch distance: 1920x1080 logical. Drives monitor scale
            -- and the XWayland apps that must scale themselves.
            ui_scale = 2,

            { output = "DP-2",     disabled = true },
            { output = "HDMI-A-2", disabled = true },
            -- bitdepth 8 + cm srgb, same reasoning as DP-2 above. With bitdepth
            -- 10, cm "auto" became "wide": the TV was told the signal is
            -- BT.2020 and the desktop was converted to match, but a fullscreen
            -- SDR game in direct scanout bypasses that conversion, so the TV
            -- stretched its sRGB pixels to BT.2020 (oversaturated games). And
            -- every scanout engage/disengage (a notification popup over the
            -- game) flipped XR30<->XR24 = full HDMI modeset = screen flash.
            -- HDR on demand still works: render:cm_auto_hdr (conf/look.lua)
            -- switches the output to HDR only while a fullscreen app presents
            -- HDR, and back on exit.
            { output = "HDMI-A-1", mode = "3840x2160@120", position = "auto",
              scale = 2, cm = "srgb", supports_hdr = 1, bitdepth = 8},
        },
    },
}

-- movie: the tv profile with a 10-bit swapchain. aquamarine derives the HDMI
-- link depth from whatever buffer is on the display plane, so a 10-bit HDR
-- player composited into an 8-bit desktop goes out as 8-bit PQ (banding), and
-- a 10-bit buffer scanned out next to an 8-bit desktop flips the link depth on
-- every popup (modeset = screen flash). With both sides at 10 bits nothing
-- flips. SDR games in this profile would flip it the other way, so it is only
-- entered around playback (scripts/movie.sh) or by hand (SUPER+SHIFT+F10) for
-- HDR games.
-- cm "hdr": the output stays in HDR (PQ) for the whole profile, SDR content
-- is mapped into it by Hyprland. "On demand" is not enough for gamescope:
-- nested gamescope exposes HDR to the game only if the host output already
-- reports HDR (bExposeHDRSupport false otherwise, so Cyberpunk/Warframe grey
-- out their HDR toggle), and Hyprland only enters HDR once a client presents
-- HDR. Permanent HDR breaks the deadlock; mpv passes HDR10 through as before.
-- Retested on 0.57.2 (2026-11-28), whose cm_auto_hdr offers HDR to any
-- fullscreen surface: Warframe under gamescope on `tv` still has no HDR option,
-- so this profile is still required for HDR games.
local movie = { vrr = 0, ui_scale = host.profiles.tv.ui_scale }
for _, spec in ipairs(host.profiles.tv) do
    local copy = {}
    for k, v in pairs(spec) do copy[k] = v end
    if copy.output == "HDMI-A-1" then copy.bitdepth = 10; copy.cm = "hdr" end
    movie[#movie + 1] = copy
end
host.profiles.movie = movie

return host
