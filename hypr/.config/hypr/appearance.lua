--------------------
---- APPEARANCE ----
--------------------

local theme = require("theme")

hl.config({
    general = {
        gaps_in = 8,
        gaps_out = 14,
        border_size = 1,

        resize_on_border = false,
        allow_tearing = false,
        layout = "dwindle",
    },

    decoration = {
        rounding = 15,
        rounding_power = 3.3,

        active_opacity = 1.0,
        inactive_opacity = 1.0,

        -- Zen Focus Veil: unfocused windows settle gently into quiet stillness.
        dim_inactive = true,
        dim_strength = 0.06,

        shadow = {
            enabled = true,
            range = 22,
            render_power = 3,
            offset = { 0, 4 },
        },

        blur = {
            enabled = true,
            variant = "haze",
            size = 6,
            passes = 3,
            noise = 0.018,
            vibrancy = 0.14,
            -- Restrained rice-paper diffusion sheen (avoiding default 0.70 rainbow iridescence).
            haze = {
                intensity = 0.28,
                iridescence = 0.08,
            },
            -- The input method's candidate panel is a Shoji veil (the theme's fcitx5 consumer).
            -- Its clear rounded corners stay unblurred (input_methods_ignorealpha, 0.2 by default).
            input_methods = true,
        },
    },
})

-- Border colours, shadow colour/range and blur parameters come from the palette (theme.lua).
hl.config(theme.settings(theme.load()))

return true
