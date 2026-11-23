# The login greeter runs on Wayland so the discrete GPU can sleep

SDDM's X11 greeter starts an Xorg server that keeps running for the whole session. On a hybrid laptop it holds the NVIDIA GPU open, so the GPU never runtime-suspends: `nvidia-smi` lists `/usr/lib/Xorg`, and the GPU's `power/runtime_suspended_time` stays at 0. The greeter therefore runs on Wayland (`DisplayServer=wayland` with weston, SDDM's default greeter compositor), which uses the GPU that drives the display and exits at login. The setting is a file in the `system` config (ADR-0001), not a hand edit in `/etc`.

## Considered Options

- Keep X11 but restrict the greeter's Xorg to the integrated GPU: the fallback, used only if the login screen theme does not work under weston.
- Leave it alone: rejected, the idle dGPU costs battery life all day.

## Consequences

- The login screen theme must render under weston, so check it with sddm-wallust-sync's `preview` before switching.
- To verify after a login: no Xorg process is running, and the GPU's `power/runtime_status` is `suspended` while `runtime_suspended_time` grows.

_Amended 2026-11-22:_ the Wayland greeter works and no Xorg runs after login, but the GPU still does not sleep: Xorg was not its only holder. Hyprland opens the NVIDIA card too (aquamarine drives every GPU, and the HDMI port and one DisplayPort are wired to the NVIDIA one), and Qt programs such as hyprpolkitagent open `/dev/nvidia0` through EGL. Letting the GPU sleep is a separate decision, because keeping Hyprland off the NVIDIA card also turns off those ports.

_Amended again 2026-11-22:_ the GPU's external outputs are given up so it can sleep. Hyprland drives only the integrated GPU: `local.lua` sets `AQ_DRM_DEVICES=/dev/dri/igpu`, a name from a udev rule in the system config, because the card numbers change across boots and the `by-path` names contain colons, the variable's separator. OpenGL apps on Wayland load only Mesa's EGL (`__EGL_VENDOR_LIBRARY_FILENAMES`), which `environment.lua` exports to systemd before it starts the polkit agent; started alongside the export, the agent missed it. HDMI-A-1 and DP-1, wired to the NVIDIA GPU, stay dark: commenting the block out of `local.lua` and logging in again brings them back.

_Amended 2026-11-23:_ Linux 7.3 starts kernel threads in an empty root (nullfs). While the nvidia module loads, it probes each GPU on such a thread, cannot open the GPU's `/sys/bus/pci/devices/<gpu>/config` there, and so takes runtime D3 to be unsupported: `/proc/driver/nvidia/gpus/<gpu>/power` reads "Disabled by default" and `power/control` stays `on`, with any driver version ([NVIDIA/open-gpu-kernel-modules#1507](https://github.com/NVIDIA/open-gpu-kernel-modules/issues/1507)). A probe started from the driver's sysfs `bind` file runs in the writing process instead and finds the file. So `nvidia-rtd3-rebind.service`, in the system config, re-probes the GPU before the display manager starts: it unloads `nvidia_drm`, `nvidia_modeset` and `nvidia_uvm`, unbinds and binds the GPU, and loads them again. It acts only where the driver would turn runtime D3 on by itself (a laptop, a GPU that does not drive the boot display, ACPI power resources on its PCIe port) and found it "Disabled by default", so it does nothing once a driver fixes the bug; delete it then. It uses `rmmod`: `modprobe -r` would unload `nvidia` too, and with it the `bind` file. It expects the nvidia module in the initramfs (mkinitcpio's `MODULES`), as here: loaded later, the module may not be there yet when the service runs, which then skips. Rejected: forcing `NVreg_DynamicPowerManagement=0x02` (the status becomes "Not supported"), and holding the kernel at 7.2 (no more kernel fixes until the driver catches up).
