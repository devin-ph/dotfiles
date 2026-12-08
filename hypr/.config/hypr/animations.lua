--------------------
---- ANIMATIONS ----
--------------------
-- Silk & Breath motion choreography (DESIGN.md §4.2): critically/gently damped springs
-- and smooth ease-out curves everywhere; zero linear curves.

local theme = require("theme")

hl.curve("breathEase", { type = "bezier", points = { { 0.22, 1.0 }, { 0.36, 1.0 } } })
-- The theme transition clock's curve ("themeClock"); borders follow it during a theme change.
theme.define_clock_curve()

-- Organic silk bezier curves: brisk initial glide (responsive on frame 1) followed by a
-- long, feathered deceleration tail at 144 Hz — zero rubbery bounce, zero abrupt stop.
hl.curve("silkWindow",    { type = "bezier", points = { { 0.19, 0.92 }, { 0.28, 1.0 } } })
hl.curve("silkWorkspace", { type = "bezier", points = { { 0.22, 0.95 }, { 0.28, 1.0 } } })

hl.animation({ leaf = "global",        enabled = true, speed = 4.2, bezier = "breathEase" })
-- border: speed 4.2, breathEase. Defined in theme.lua, which restores it after a theme change.
hl.animation(theme.border_animation)
hl.animation({ leaf = "borderangle",   enabled = true, speed = 4.2, bezier = "breathEase" })
hl.animation({ leaf = "windows",       enabled = true, speed = 4.2, bezier = "silkWindow" })
hl.animation({ leaf = "windowsIn",     enabled = true, speed = 4.0, bezier = "silkWindow",    style = "popin 90%" })
hl.animation({ leaf = "windowsOut",    enabled = true, speed = 3.0, bezier = "silkWindow",    style = "popin 93%" })
hl.animation({ leaf = "windowsMove",   enabled = true, speed = 4.2, bezier = "silkWindow" })
hl.animation({ leaf = "fade",          enabled = true, speed = 2.8, bezier = "breathEase" })
hl.animation({ leaf = "fadeIn",        enabled = true, speed = 2.6, bezier = "breathEase" })
hl.animation({ leaf = "fadeOut",       enabled = true, speed = 2.0, bezier = "breathEase" })
hl.animation({ leaf = "fadeDim",       enabled = true, speed = 2.8, bezier = "breathEase" })
hl.animation({ leaf = "layers",        enabled = true, speed = 3.2, bezier = "breathEase" })
hl.animation({ leaf = "layersIn",      enabled = true, speed = 3.2, bezier = "breathEase",    style = "fade" })
hl.animation({ leaf = "layersOut",     enabled = true, speed = 2.2, bezier = "breathEase",    style = "fade" })
hl.animation({ leaf = "fadeLayersIn",  enabled = true, speed = 2.4, bezier = "breathEase" })
hl.animation({ leaf = "fadeLayersOut", enabled = true, speed = 1.8, bezier = "breathEase" })
hl.animation({ leaf = "workspaces",    enabled = true, speed = 4.6, bezier = "silkWorkspace", style = "slide" })
hl.animation({ leaf = "workspacesIn",  enabled = true, speed = 4.6, bezier = "silkWorkspace", style = "slide" })
hl.animation({ leaf = "workspacesOut", enabled = true, speed = 4.6, bezier = "silkWorkspace", style = "slide" })
hl.animation({ leaf = "zoomFactor",    enabled = true, speed = 4.6, bezier = "breathEase" })
