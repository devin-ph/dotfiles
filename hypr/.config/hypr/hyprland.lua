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


---------------
---- LOCAL ----
---------------

-- This machine's own settings (its outputs, its GPU's environment, binds for its keys), kept
-- out of the repo. Loaded last, so it can override anything above.
if package.searchpath("local", package.path) then
    require("local")
end

