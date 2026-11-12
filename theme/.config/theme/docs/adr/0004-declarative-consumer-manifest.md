# Consumers are declared in one manifest, not coded into the updater

Each consumer (its template, destinations, validation, phase, how it is told to change, and whether it is optional) is one declarative entry that the updater reads; the build → validate → atomic swap → rollback engine stays generic. Previously a consumer had to be added in four separate places in the updater, which is how dead consumers (Waybar) and unused outputs (window glass alpha) accumulated unnoticed.
