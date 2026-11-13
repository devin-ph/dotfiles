#!/usr/bin/env python3
"""Exit 0 once awww shows WALLPAPER on every output, else 1 after DEADLINE seconds.

  verify-awww.py WALLPAPER

theme-update's post phase runs it after each activation (within a 5 s timeout). awww reports
the new image as soon as its transition starts, about half a second after `awww img`; a daemon
still busy with the transitions of rapid earlier changes can take longer, so this keeps asking
until the deadline rather than for a fixed number of tries. Paths are compared resolved, since
a wallpaper may be a symlink (the dotfiles' samples are).
"""
import json
from pathlib import Path
import subprocess
import sys
import time

DEADLINE = 3.0       # seconds; plus at most one QUERY_TIMEOUT, inside theme-update's 5 s
QUERY_TIMEOUT = 1.0
INTERVAL = 0.1


def matches(data, wallpaper):
    images = [output.get('displaying', {}).get('image', '')
              for outputs in data.values() for output in outputs]
    return bool(images) and all(image and Path(image).resolve() == wallpaper for image in images)


def main():
    if len(sys.argv) != 2:
        print(__doc__.strip().splitlines()[2].strip(), file=sys.stderr)
        return 2
    wallpaper = Path(sys.argv[1]).resolve()
    deadline = time.monotonic() + DEADLINE
    while True:
        try:
            result = subprocess.run(['awww', 'query', '-j'], capture_output=True, text=True,
                                    check=True, timeout=QUERY_TIMEOUT)
            if matches(json.loads(result.stdout), wallpaper):
                return 0
        except (OSError, ValueError, subprocess.SubprocessError, AttributeError, TypeError):
            pass
        if time.monotonic() >= deadline:
            break
        time.sleep(INTERVAL)
    print(f'Wallpaper daemon did not show {wallpaper} on every output within {DEADLINE:g} s.',
          file=sys.stderr)
    return 1


if __name__ == '__main__':
    sys.exit(main())
