--------------
---- RULES ----
---------------

hl.window_rule({
    name  = "fix-xwayland-drags",
    match = {
        class      = "^$",
        title      = "^$",
        xwayland   = true,
        float      = true,
        fullscreen = false,
        pin        = false,
    },

    no_focus = true,
})

-- Kitty: native background_opacity handles glass; full buffer opacity is 1.0 for crisp text
hl.window_rule({
    name = "kitty-appearance",
    match = {
        class = "^(kitty|drop-down-terminal)$",
    },
    opacity = "1.0 override 1.0 override 1.0 override",
})

-- The drop-down terminal (Super+`, keybinds.lua) lives on its own special workspace, floating at
-- the top centre, just below the bar.
hl.window_rule({
    name      = "drop-down-terminal",
    match     = { class = "^drop-down-terminal$" },
    workspace = "special:drop-down",
    float     = true,
    size      = "monitor_w*0.6 monitor_h*0.45",
    move      = "monitor_w*0.2 56",
})

-- Discord: BetterDiscord native CSS handles glass; full buffer opacity is 1.0 to prevent double-alpha
hl.window_rule({
    name = "discord-glass",
    match = {
        class = "^discord$",
    },
    opacity = "1.0 override 1.0 override 1.0 override",
})

-- Spotify: no native alpha, so the whole window is faded by the glass policy (theme.lua)
do
    local theme = require("theme")
    theme.spotify_rule(theme.load())
end

hl.window_rule({
    name = "zen-protection",
    match = {
        class = "^zen$",
    },
    opacity = "1.0 override 1.0 override 1.0 override",
})


-- The UI host's annotator and pins are ordinary windows (class org.quickshell). The annotator
-- opens floating in the middle at the size Super+Space gives; pins float on every workspace in
-- the bottom-right corner at the size they ask for (Pins.qml keeps them small).
hl.window_rule({
    name  = "annotator-floating",
    match = { class = "^org\\.quickshell$", title = "^Annotator$" },
    float = true,
    center = true,
    size  = "monitor_w*0.7 monitor_h*0.7",
})
hl.window_rule({
    name  = "pin-floating",
    match = { class = "^org\\.quickshell$", title = "^Pin [0-9]+$" },
    float = true,
    move  = "monitor_w-window_w-16 monitor_h-window_h-16",
    pin   = true,
})

hl.layer_rule({ match = { namespace = "^quickshell$" }, blur = true, blur_popups = true, ignore_alpha = 0.2 })
-- The UI host's OSD: a click-through overlay drawn on the shared glass surface.
hl.layer_rule({ match = { namespace = "^q0-osd$" }, blur = true, ignore_alpha = 0.2 })
-- The UI host's launcher: a glass card on a transparent, full-screen overlay;
-- ignore_alpha keeps the clear backdrop unblurred. The wallpaper picker (q0-picker)
-- has no rule: its layer is opaque (the wallpaper it shows), and it blurs that itself.
hl.layer_rule({ match = { namespace = "^q0-launcher$" }, blur = true, ignore_alpha = 0.2 })
-- The UI host's Key guide: a Washi card on a transparent overlay, like the launcher.
hl.layer_rule({ match = { namespace = "^q0-keyguide$" }, blur = true, ignore_alpha = 0.2 })
-- The UI host's Polkit prompt (S22): a centred Washi card on a transparent overlay,
-- matching the launcher and key guide with breathEase fade; ignore_alpha keeps the backdrop crisp.
hl.layer_rule({ match = { namespace = "^q0-polkit$" }, blur = true, ignore_alpha = 0.2, animation = "fade" })
-- The UI host's power overlay: blurs the whole screen behind it (no ignore_alpha: its veil is
-- translucent everywhere).
hl.layer_rule({ match = { namespace = "^q0-power$" }, blur = true })
-- The UI host's notification popups: glass cards in an overlay layer. The control
-- centre is the bar's controls popup, blurred by the bar's blur_popups.
hl.layer_rule({ match = { namespace = "^q0-notifications$" }, blur = true, ignore_alpha = 0.2 })
