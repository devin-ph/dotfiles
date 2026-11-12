--------------------
---- APPEARANCE ----
--------------------

local theme = require("theme")

hl.config({
    general = {
        gaps_in = 5,
        gaps_out = 10,
        border_size = 2,

        resize_on_border = false,
        allow_tearing = false,
        layout = "dwindle",
    },

    decoration = {
        rounding = 10,
        rounding_power = 2,

        active_opacity = 1.0,
        inactive_opacity = 1.0,

        shadow = {
            enabled = true,
            range = 4,
            render_power = 3,
        },

        blur = {
            enabled = true,
            vibrancy = 0.1696,
        },
    },
})

-- Border colours, shadow colour and blur size/passes come from the palette (theme.lua).
hl.config(theme.settings(theme.load()))

return true
