#!/usr/bin/env python3
"""One recording for the UI host (Recorder.qml): wf-recorder until it is stopped, then a toast.

    record.py STATE FILE AUDIO -- WF-RECORDER-TARGET...

STATE is a JSON file the UI host reads: {"pid", "file", "started"} while wf-recorder runs, then
{"pid": 0, ..., "ended", "code"}. Stopping is the UI host sending wf-recorder SIGINT (this script
forwards SIGINT and SIGTERM too), so the file is finished properly. AUDIO is none, system (the
default sink's monitor), mic (the default source) or both; wf-recorder records one source, so
both are mixed into a null sink for the length of the recording. The target is `-g "X,Y WxH"`
(global logical pixels) or `-o OUTPUT`.

The video is H.264 at 60 fps, encoded through VA-API on a GPU with a Mesa driver (the integrated
one on a hybrid laptop, so the discrete GPU stays asleep), or by the CPU when there is none or
wf-recorder cannot encode on it. The UI host starts this detached, so a recording outlives a
reload or a crash of the UI host; the toast comes from here for the same reason.
"""
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import time

APP = 'Recording'
ENTRY = 'q0-recording'
MIX_SINK = 'q0-recording'


def write_state(path, state):
    tmp = path.with_suffix('.tmp')
    tmp.write_text(json.dumps(state) + '\n')
    tmp.replace(path)


def notify(*args):
    subprocess.run(['notify-send', '-a', APP, '-h', f'string:desktop-entry:{ENTRY}', *args],
                   stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)


MESA = ('amdgpu', 'radeon', 'i915', 'xe')


def render_node():
    """A render node Mesa's VA-API drives, the GPU the firmware booted on first, if any."""
    found = []
    for card in sorted(Path('/sys/class/drm').glob('card[0-9]*')):
        device = card / 'device'
        if '-' in card.name or not (device / 'driver').exists():
            continue
        if (device / 'driver').resolve().name not in MESA:
            continue
        try:
            booted = (device / 'boot_vga').read_text().strip() == '1'
        except OSError:
            booted = False
        nodes = sorted((device / 'drm').glob('renderD*'))
        if nodes:
            found.append((not booted, f'/dev/dri/{nodes[0].name}'))
    return min(found)[1] if found else None


def pactl(*args):
    return subprocess.run(['pactl', *args], capture_output=True, text=True, check=True).stdout.strip()


def audio_device(audio, modules):
    """The source wf-recorder records, loading the mix's modules into `modules` for `both`."""
    if audio == 'system':
        return pactl('get-default-sink') + '.monitor'
    if audio == 'mic':
        return pactl('get-default-source')
    if audio != 'both':
        return None
    sink, source = pactl('get-default-sink'), pactl('get-default-source')
    # A mix left behind by a recording that never cleaned up.
    for line in pactl('list', 'short', 'modules').splitlines():
        if f'sink_name={MIX_SINK}' in line or f'sink={MIX_SINK}' in line:
            subprocess.run(['pactl', 'unload-module', line.split()[0]], check=False)
    modules.append(pactl('load-module', 'module-null-sink', f'sink_name={MIX_SINK}',
                         'sink_properties=device.description=Recording'))
    for origin in (sink + '.monitor', source):
        modules.append(pactl('load-module', 'module-loopback', f'source={origin}', f'sink={MIX_SINK}',
                             'latency_msec=30', 'source_dont_move=true', 'sink_dont_move=true'))
    return MIX_SINK + '.monitor'


def probe(file):
    """The length in seconds of a finished video, or None if it holds none."""
    out = subprocess.run(['ffprobe', '-v', 'error', '-select_streams', 'v:0', '-show_entries',
                          'stream=codec_type:format=duration', '-of', 'json', file],
                         capture_output=True, text=True, check=False)
    try:
        data = json.loads(out.stdout)
        return float(data['format']['duration']) if data['streams'] else None
    except (ValueError, KeyError):
        return None


def clock(seconds):
    s = round(seconds)
    return f'{s // 3600}:{s % 3600 // 60:02}:{s % 60:02}' if s >= 3600 else f'{s // 60}:{s % 60:02}'


def main():
    state_path, file, audio = Path(sys.argv[1]), sys.argv[2], sys.argv[3]
    target = sys.argv[5:] if sys.argv[4:5] == ['--'] else sys.argv[4:]
    run_dir = state_path.parent
    run_dir.mkdir(mode=0o700, parents=True, exist_ok=True)
    Path(file).parent.mkdir(parents=True, exist_ok=True)
    log = run_dir / 'recording.log'

    # VA-API first; wf-recorder's default, x264 on the CPU, if that fails at once.
    node = render_node()
    encoders = ([['-c', 'h264_vaapi', '-d', node]] if node else []) + [[]]
    modules = []
    try:
        device = audio_device(audio, modules)
    except (OSError, subprocess.CalledProcessError):
        device = None
        notify('-u', 'critical', 'Recording without sound', 'Could not reach the audio server.')
    sound = [f'--audio={device}'] if device else []

    started = int(time.time() * 1000)
    running = {'recorder': None, 'stopped': False}

    def stop(*_):
        running['stopped'] = True
        if running['recorder']:
            running['recorder'].send_signal(signal.SIGINT)
    for sig in (signal.SIGINT, signal.SIGTERM, signal.SIGHUP):
        signal.signal(sig, stop)

    code, error = -1, None
    for encoder in encoders:
        argv = ['wf-recorder', '-y', '-r', '60', *encoder, *target, *sound, '-f', file]
        try:
            with open(log, 'w') as out:
                running['recorder'] = subprocess.Popen(argv, stdin=subprocess.DEVNULL, stdout=out,
                                                       stderr=out, start_new_session=True)
        except OSError as e:
            error = f'Could not start wf-recorder: {e.strerror}.'
            break
        write_state(state_path, {'pid': running['recorder'].pid, 'file': file, 'started': started})
        began = time.monotonic()
        code = running['recorder'].wait()
        if code == 0 or running['stopped'] or time.monotonic() - began > 3:
            break
    for module in reversed(modules):
        subprocess.run(['pactl', 'unload-module', module], check=False)
    write_state(state_path, {'pid': 0, 'file': file, 'started': started,
                             'ended': int(time.time() * 1000), 'code': code})

    seconds = probe(file) if os.path.exists(file) else None
    if seconds is None:
        if os.path.exists(file):
            os.remove(file)
        if not error:
            lines = [l for l in log.read_text(errors='replace').splitlines() if l.strip()]
            error = lines[-1] if lines else f'wf-recorder exited with {code}.'
        notify('-u', 'critical', 'Recording failed', error)
        return
    # A still from the first second for the toast; old ones go, as old captures do.
    for old in run_dir.glob('recording-*.png'):
        if time.time() - old.stat().st_mtime > 7200:
            old.unlink(missing_ok=True)
    still = run_dir / f'recording-{started}.png'
    subprocess.run(['ffmpeg', '-v', 'error', '-y', '-ss', str(min(1.0, seconds / 2)), '-i', file,
                    '-frames:v', '1', '-vf', 'scale=640:-2', str(still)],
                   stdin=subprocess.DEVNULL, check=False)
    hints = ['-h', f'string:recording_path:{file}', '-h', f'string:x-q0-detail:{clock(seconds)}']
    if still.exists():
        hints += ['-h', f'string:image-path:{still}', '-h', 'boolean:x-q0-preview:true']
    notify('-t', '8000', *hints, 'Recording saved')


if __name__ == '__main__':
    main()
