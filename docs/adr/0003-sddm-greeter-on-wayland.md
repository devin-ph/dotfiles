# The login greeter runs on Wayland so the discrete GPU can sleep

SDDM's X11 greeter starts an Xorg server that keeps running for the whole session. On a hybrid laptop it holds the NVIDIA GPU open, so the GPU never runtime-suspends: `nvidia-smi` lists `/usr/lib/Xorg`, and the GPU's `power/runtime_suspended_time` stays at 0. The greeter therefore runs on Wayland (`DisplayServer=wayland` with weston, SDDM's default greeter compositor), which uses the GPU that drives the display and exits at login. The setting is a file in the `system` config (ADR-0001), not a hand edit in `/etc`.

## Considered Options

- Keep X11 but restrict the greeter's Xorg to the integrated GPU: the fallback, used only if the login screen theme does not work under weston.
- Leave it alone: rejected, the idle dGPU costs battery life all day.

## Consequences

- The login screen theme must render under weston, so check it with sddm-wallust-sync's `preview` before switching.
- To verify after a login: no Xorg process is running, and the GPU's `power/runtime_status` is `suspended` while `runtime_suspended_time` grows.
