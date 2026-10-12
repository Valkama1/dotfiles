---@module 'hl'
-- Keyboard, pointer and touchpad.
-- https://wiki.hypr.land/Configuring/Basics/Variables/#input

hl.config({
    input = {
        kb_layout     = "us,se,jp",
        kb_options    = "grp:win_space_toggle",
        follow_mouse  = 0,
        accel_profile = "flat",
        sensitivity   = 0,
        repeat_rate   = 70,
        repeat_delay  = 300,

        touchpad = {
            scroll_factor  = 0.2,
            natural_scroll = false,
        },
    },
})

-- https://wiki.hypr.land/Configuring/Advanced-and-Cool/Gestures/
hl.gesture({
    fingers   = 3,
    direction = "horizontal",
    action    = "workspace",
})
