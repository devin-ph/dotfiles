#!/usr/bin/env python3
"""Focus the window a clicked notification came from (Notifications.activate; ticket 13).

Ported from SwayNC's focus-window script (~/.local/bin/swaync-focus-window.py). Finds the
Hyprland client by the sender's process ancestry, then by desktop entry, app name and
StartupWMClass, switches to its workspace and focuses it. With no match it launches the
desktop entry. Does nothing outside a Hyprland session.
"""
import argparse
import json
import os
import re
import subprocess

APP_DIRS = (
    os.path.expanduser('~/.local/share/applications'),
    '/usr/share/applications',
    '/usr/local/share/applications',
    '/var/lib/flatpak/exports/share/applications',
    os.path.expanduser('~/.local/share/flatpak/exports/share/applications'),
)


def clean(text):
    return re.sub(r'[^a-z0-9]', '', (text or '').lower())


def ancestors(pid):
    chain = [pid]
    current = pid
    while current > 1:
        try:
            with open(f'/proc/{current}/status') as status:
                parent = next(int(line.split()[1]) for line in status if line.startswith('PPid:'))
        except (OSError, StopIteration, ValueError):
            break
        if parent <= 0 or parent in chain:
            break
        chain.append(parent)
        current = parent
    return chain


def desktop_names(entry):
    names = set()
    for directory in APP_DIRS:
        for candidate in (f'{entry}.desktop', f'{entry.lower()}.desktop'):
            path = os.path.join(directory, candidate)
            if not os.path.isfile(path):
                continue
            try:
                with open(path, errors='ignore') as desktop:
                    for line in desktop:
                        key, _, value = line.strip().partition('=')
                        value = value.strip()
                        if key == 'StartupWMClass' and value:
                            names.add(value)
                        elif key == 'Exec' and value:
                            names.add(os.path.basename(value.split()[0]))
                        elif key == 'Name' and value:
                            names.add(value)
            except OSError:
                pass
    return names


def dispatch(command):
    subprocess.run(['hyprctl', 'dispatch', command], capture_output=True, text=True)


def best_client(clients, args):
    if args.pid.isdigit():
        chain = set(ancestors(int(args.pid)))
        for client in clients:
            if client.get('pid') in chain:
                return client
    names = set()
    if args.desktop_entry:
        names.add(args.desktop_entry)
        names.update(desktop_names(args.desktop_entry))
    if args.app_name:
        names.add(args.app_name)
    targets = set()
    for name in names:
        if clean(name):
            targets.add(clean(name))
        for part in name.lower().split('.'):
            if clean(part) and clean(part) not in {'org', 'com', 'net', 'desktop', 'app'}:
                targets.add(clean(part))
    scored = []
    for client in clients:
        klass, initial = clean(client.get('class')), clean(client.get('initialClass'))
        title, initial_title = clean(client.get('title')), clean(client.get('initialTitle'))
        score = 0
        for target in targets:
            if target in (klass, initial):
                score = max(score, 100)
            # Substrings only of non-empty names: '' is in every string, so an unnamed or
            # XWayland window would match any app.
            elif any(name and (target in name or name in target) for name in (klass, initial)):
                score = max(score, 80)
            elif target in initial_title or target in title:
                score = max(score, 60)
        summary = clean(args.summary)
        if score and len(summary) >= 3 and summary in title:
            score += 15
        if score:
            scored.append((score, -client.get('focusHistoryID', 999), client))
    return max(scored, key=lambda s: s[:2])[2] if scored else None


def main():
    parser = argparse.ArgumentParser()
    for option in ('--app-name', '--desktop-entry', '--pid', '--summary'):
        parser.add_argument(option, default='')
    args = parser.parse_args()
    if not os.environ.get('HYPRLAND_INSTANCE_SIGNATURE'):
        return
    try:
        clients = json.loads(subprocess.check_output(['hyprctl', 'clients', '-j']))
    except (OSError, subprocess.CalledProcessError, ValueError):
        return
    client = best_client(clients or [], args)
    if not client:
        if args.desktop_entry:
            subprocess.Popen(['gtk-launch', args.desktop_entry], stdout=subprocess.DEVNULL,
                             stderr=subprocess.DEVNULL, start_new_session=True)
        return
    workspace = client.get('workspace') or {}
    name, number = workspace.get('name'), workspace.get('id')
    if name and name.startswith('special:'):
        dispatch(f'hl.dsp.focus({{ workspace = "{name}" }})')
    elif number is not None:
        dispatch(f'hl.dsp.focus({{ workspace = {number} }})')
    if client.get('address'):
        dispatch(f'hl.dsp.focus({{ window = "address:{client["address"]}" }})')


if __name__ == '__main__':
    main()
