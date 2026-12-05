------------------
---- MONITORS ----
------------------

require("monitor")


-------------------
---- AUTOSTART ----
-------------------

require("autostart")


---------------------
---- ENVIRONMENT ----
---------------------

require("environment")


--------------------
---- APPEARANCE ----
--------------------

require("appearance")


--------------------
---- ANIMATIONS ----
--------------------

require("animations")


----------------
---- LAYOUT ----
----------------

require("layout")


---------------
---- INPUT ----
---------------

require("input")


---------------------
---- KEYBINDINGS ----
---------------------

require("keybinds")


---------------
---- RULES ----
---------------

require("rules")


--------------
---- MISC ----
--------------

require("misc")


------------------
---- SETTINGS ----
------------------

-- What Settings' Input page changes (key repeat, the touchpad, the mouse), written by the UI host
-- and kept out of the repo (docs/adr/0009). A broken file must not keep local.lua from loading:
-- its error is raised once local.lua has run.
local settings_ok, settings_error = true, nil
if package.searchpath("settings", package.path) then
    settings_ok, settings_error = pcall(require, "settings")
end


---------------
---- LOCAL ----
---------------

-- This machine's own settings (its outputs, its GPU's environment, binds for its keys), kept
-- out of the repo. Loaded last, so it can override anything above.
if package.searchpath("local", package.path) then
    require("local")
end

if not settings_ok then error(settings_error, 0) end

