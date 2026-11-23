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
            -- The input method's candidate panel is glass (the theme's fcitx5 consumer). Its
            -- clear rounded corners stay unblurred (input_methods_ignorealpha, 0.2 by default).
            input_methods = true,
        },
    },
})

-- Border colours, shadow colour and blur size/passes come from the palette (theme.lua).
hl.config(theme.settings(theme.load()))

return true
