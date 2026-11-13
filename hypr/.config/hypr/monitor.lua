------------------
---- MONITORS ----
------------------

-- Every output at its preferred mode, placed automatically. A machine that wants more (its
-- highest refresh rate, a scale, several screens side by side) says so in local.lua, which
-- hypr/hook seeds from the outputs it finds.
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = 1,
})
