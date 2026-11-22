# System restore points are Timeshift rsync snapshots, with a copy of /boot

The root filesystem is ext4, so the restore points are Timeshift snapshots in rsync mode, stored on the root partition. They are taken before every pacman upgrade (a pacman hook in the `system` config) and once a week, keeping 5 pre-upgrade and 3 weekly snapshots. They exclude `/home/**` and the pacman cache: they restore the system, not the user's files, and they are not a backup because they share the disk they protect. Arch has no cron by default, so Timeshift's own schedule never fires: the weekly snapshot runs from a systemd timer.

`/boot` is a separate vfat partition. Restoring `/` alone would leave a kernel and initramfs on `/boot` that do not match the restored modules, and the system would not boot. So restoring also puts back the kernel, initramfs and microcode from the snapshot (README: Restoring the system).

_Amended 2026-11-22:_ this ADR first said that rsync mode does not snapshot `/boot`, so each run would copy it into the root filesystem first. The first snapshot showed otherwise: Timeshift's rsync crosses into mounted filesystems, so every snapshot already holds `/boot` (kernel, initramfs, microcode and the EFI directory). The copy was dropped. The snapshot script warns when `/boot` holds no kernel, since a snapshot taken with `/boot` unmounted could not restore one.

## Considered Options

- btrfs with snapper: rejected, it means reformatting the root partition.
- Timeshift with its default schedule: rejected, it relies on cron.
