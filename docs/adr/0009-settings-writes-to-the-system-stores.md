# Settings writes straight into the system's own stores

Settings is a window of the UI host with one page per area of the system (Sound first; Network, Bluetooth, Power, Input and About & updates follow). A page changes the system where the system keeps that setting: PipeWire and WirePlumber for sound, NetworkManager for networks, BlueZ for Bluetooth, sysfs for the battery, GSettings for GTK. The UI host keeps no copy of any of it: a page reads the store each time it shows, so a change made elsewhere (`wpctl`, `nmcli`, another tool) is what the page shows next, and nothing is lost when the UI host restarts. What belongs to Hyprland (touchpad, key repeat, the mouse) goes into a generated `~/.config/hypr/settings.lua`, kept out of the repo and loaded before `local.lua`, so the machine's own `local.lua` still wins, as the README promises.

A copy in the UI host would have to be applied at every login and kept in step with every other tool that writes the same store, and the two would drift: a default device or a DNS server set from a terminal would be undone by the shell's copy. The stores already persist what they hold; WirePlumber, for one, keeps the default devices and each app's volume and device across reboots.

## Considered Options

- Keep Settings' choices in the UI host's state and apply them at start: rejected for the reason above. The one exception predates Settings: the charge limit is kept by the UI host because the firmware forgets it at every boot (the system config's udev rule only makes it writable).
- Write Hyprland's settings into `local.lua`: rejected. That file is the user's, written once by `hypr/hook` and edited by hand; a generated block inside it would be overwritten or would overwrite.
- Deeper sheet pages instead of a window: rejected. A page holds everything about its area, which is more than a sheet should, and a window can stay open while other windows are used.

## Consequences

- A page can only offer what its store can do. Sound's noise filter shows it: EasyEffects, whose filtered microphone is the default input, picks the microphone it listens to itself (the one with the highest priority) and has no way for another program to tell it otherwise. So choosing a lower microphone makes that one the default input on its own, without the filter, until another choice.
- EasyEffects handles only the microphone. Left at its defaults it pulls every app's recording into its filter, even from a microphone chosen to be used without it, and every app's playback through its output chain, which is empty; `easyeffects-login` turns both off in EasyEffects' settings before it starts it.
- WirePlumber's switch of a Bluetooth headset to its call profile whenever something records is off (the `pipewire` config): with the filter as the default input, every call would otherwise take the headset's microphone. The headset's microphone is there once it is chosen as the input.
- A control centre panel keeps everything its page has for its side, drawn from the same parts, so the two never differ and a panel is enough without opening the window, which will hold many pages. Sound leaves two things out of both: an app's own output device (an app plays where the output goes) and the sound cards' profiles (WirePlumber picks them, and the one worth changing, a Bluetooth headset's call profile, is chosen through the headset's microphone in Input).
- The laptop's speakers can be chosen while headphones are in the jack, though ALSA calls them unavailable then. WirePlumber never makes a sink with an unavailable port the default, so it moves the default to EasyEffects' sink, which plays to them; the shell keeps showing the chosen card as the output, and its volume keys change that card. Without EasyEffects running, that choice has no sink to play through.
- pavucontrol is no longer needed: the control centre's Output and Input panels end in Sound settings…, which opens the Sound page.
- The launcher lists Settings and its pages from Settings' own list of pages, not from a desktop entry written for it; the system's own settings apps stay in the launcher as they are.
- `settings.lua` is generated, like `local.lua` it is never committed, and Hyprland must load it after the repo's own modules and before `local.lua`.
