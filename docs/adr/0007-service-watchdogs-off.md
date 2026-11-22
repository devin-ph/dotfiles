# Service watchdogs are off, because the clock keeps running through suspend

This machine can only suspend to idle (s2idle): its firmware offers no S3. Suspend-to-idle stops the kernel's tick only when every CPU enters an idle state that supports it, and `processor.max_cstate=1` (ADR-0002) leaves only POLL and C1, neither of which does. So the tick never stops, `CLOCK_MONOTONIC` keeps counting through the sleep, and systemd, which times service watchdogs on that clock, counts the whole sleep as time without a ping. After a sleep longer than 3 minutes it killed systemd-logind, systemd-udevd and systemd-journald on wake. The rest followed: NetworkManager never got logind's wake signal and kept Wi-Fi off, the new logind announced seat0 again so SDDM started a second greeter, and the Hyprland session died. A drop-in in the system config (`/etc/systemd/system/service.d/10-no-watchdog.conf`) sets `WatchdogSec=0` for every service.

## Considered Options

- Re-enable C2 only while suspending, so that suspend-to-idle works as designed: rejected. It changes a hardware stability workaround (ADR-0002), and the faulty cores may not survive the deeper state.
- Hibernate instead of suspending: not now. It needs a swap file on disk (there is only zram) and resume arguments on the kernel command line. It would also end the battery drain described below.
- Raise each watchdog to a day: rejected, because a laptop can sleep longer than any limit.

## Consequences

- A hung logind, udevd or journald is no longer restarted automatically.
- A running service keeps the watchdog it started with: the drop-in takes effect at the next boot.
- Suspend stays shallow. With the cores held in C1 the SoC never reaches its deepest state: the kernel logs `amd_pmc: Last suspend didn't reach deepest state`, and `/sys/power/suspend_stats/total_hw_sleep` stays 0. A sleeping laptop drains its battery faster than it otherwise would.
- A user service with its own watchdog would still be killed by a long sleep. None has one.
- The NVIDIA driver's `NV_ERR_NO_MEMORY` line at suspend entry is harmless: the kernel's own timestamps (`_SOURCE_MONOTONIC_TIMESTAMP`) show that suspend went on 0.5 s later. The journal's timestamps there are the moment the frozen journald received the lines, which first made it look like a 19-minute stall in the driver.
