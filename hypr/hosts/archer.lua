-- Monitor profiles for "archer" (the desktop).
-- Selected by ~/.config/hypr/lib/monitors.lua; switched by
-- ~/.config/hypr/scripts/monitor-toggle.sh.
return {
    default_profile = "gaming",

    profiles = {
        -- Desk: main 240Hz panel plus a portrait secondary above-left.
        gaming = {
            -- Adaptive sync for fullscreen windows only (2): engages in games,
            -- never on the desktop. MangoHud fps_limit 236 keeps DP-2 inside
            -- its VRR window. Set back to 0 if the panel flickers.
            vrr = 2,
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
            -- HDR on demand, not desktop-wide. cm "auto" resolves to "wide" at
            -- bitdepth 10, so the desktop stays SDR with correct colors;
            -- render:cm_auto_hdr (conf/look.lua) switches the output to HDR
            -- only while a fullscreen app actually presents HDR, and back on
            -- exit. sdrbrightness/saturation apply during that window, to any
            -- SDR surface composited alongside.
            { output = "HDMI-A-1", mode = "3840x2160@120", position = "auto",
              scale = 2, cm = "auto", supports_hdr = 1, bitdepth = 10},
        },
    },
}
