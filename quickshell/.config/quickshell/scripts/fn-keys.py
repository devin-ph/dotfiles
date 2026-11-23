#!/usr/bin/python3
"""What the firmware's own Fn keys change, for the OSD (Osd.qml): one line per change.

    keyboard LEVEL MAX   the keyboard backlight, from its brightness_hw_changed attribute, which
                         only the keys write (not brightnessctl or the UI host)
    profile NAME         the platform profile (quiet, balanced, performance...), which Fn+F5
                         cycles on ASUS laptops; power-profiles-daemon writes it too

The firmware acts on these keys itself, and the input layer never sees them, so there is no bind
to hang the OSD on. Sysfs tells a reader that such an attribute changed through poll() (POLLPRI,
POLLERR), after which it is read again. Nothing is printed for the values found at start. Exits
at once on a machine with neither.
"""
import os
from pathlib import Path
import select
import sys


def read(fd):
    """The attribute's value; reading it also re-arms poll()."""
    os.lseek(fd, 0, os.SEEK_SET)
    try:
        return os.read(fd, 128).decode().strip()
    except OSError:  # brightness_hw_changed has no value until the first key press
        return None


def main():
    watched = {}
    for led in sorted(Path('/sys/class/leds').glob('*::kbd_backlight')):
        changed = led / 'brightness_hw_changed'
        try:
            top = int((led / 'max_brightness').read_text())
            watched[os.open(changed, os.O_RDONLY)] = ('keyboard', top)
        except (OSError, ValueError):
            continue
    try:
        watched[os.open('/sys/firmware/acpi/platform_profile', os.O_RDONLY)] = ('profile', None)
    except OSError:
        pass
    if not watched:
        return
    poller = select.poll()
    for fd in watched:
        read(fd)
        poller.register(fd, select.POLLPRI | select.POLLERR)
    while True:
        for fd, _ in poller.poll():
            kind, top = watched[fd]
            value = read(fd)
            if value is None:
                continue
            print(f'keyboard {value} {top}' if kind == 'keyboard' else f'profile {value}', flush=True)


if __name__ == '__main__':
    try:
        main()
    except KeyboardInterrupt:
        sys.exit(0)
