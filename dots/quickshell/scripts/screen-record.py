#!/usr/bin/env python3
"""Records the screen with gpu-screen-recorder for the bar's control.

`start` stays alive for the whole recording, apart from Quickshell, so that a reload of the bar
does not cut the video. It tells what it does in a state file that the bar watches; `stop` and
`pause` signal it. `check` repairs the state that a recorder which died left behind.
"""
import argparse
import ctypes
import fcntl
import json
import os
from pathlib import Path
import signal
import subprocess
import sys
import time

RUNTIME = Path(os.environ.get('XDG_RUNTIME_DIR') or f'/run/user/{os.getuid()}') / 'hypr-screen-record'
STATE = RUNTIME / 'state.json'
IDLE = {'phase': 'idle', 'last': ''}
# For the panel to leave the screen, and for slurp's own overlay.
SETTLE = float(os.environ.get('SCREEN_RECORD_SETTLE', .35))


def read():
    try:
        value = json.loads(STATE.read_text())
        return value if isinstance(value, dict) else dict(IDLE)
    except (OSError, ValueError):
        return dict(IDLE)


def write(state):
    draft = STATE.with_suffix('.tmp')
    draft.write_text(json.dumps(state))
    draft.replace(STATE)


def lock():
    """The lock that a recorder holds while it lives, or None if another one has it."""
    RUNTIME.mkdir(mode=0o700, parents=True, exist_ok=True)
    held = open(RUNTIME / 'lock', 'w')
    try:
        fcntl.flock(held, fcntl.LOCK_EX | fcntl.LOCK_NB)
    except BlockingIOError:
        held.close()
        return None
    return held


def repair():
    """True if nobody records; the state then says so."""
    held = lock()
    if held is None:
        return False
    last = str(read().get('last') or '')
    write({'phase': 'idle', 'last': last if Path(last).is_file() else ''})
    held.close()
    return True


def folder():
    try:
        videos = subprocess.run(['xdg-user-dir', 'VIDEOS'], capture_output=True, text=True).stdout.strip()
    except OSError:
        videos = ''
    # Without a folder of its own, xdg-user-dir answers with the home.
    if not videos or Path(videos) == Path.home():
        videos = Path.home() / 'Videos'
    return Path(videos) / 'Screencasts'


def boxes():
    """The windows on screen, for a click to pick one instead of drawing the area."""
    def ask(what):
        return json.loads(subprocess.run(['hyprctl', what, '-j'], capture_output=True, text=True, timeout=3).stdout)
    try:
        monitors, clients = ask('monitors'), ask('clients')
        shown = {monitor[kind]['name'] for monitor in monitors for kind in ('activeWorkspace', 'specialWorkspace')}
        screens = [(m['x'], m['y'], round(m['width'] / m['scale']), round(m['height'] / m['scale'])) for m in monitors]
        windows = [(*c['at'], *c['size']) for c in clients if c['mapped'] and not c['hidden'] and c['workspace']['name'] in shown]
    except (OSError, ValueError, KeyError, TypeError, subprocess.SubprocessError):
        return ''
    return ''.join(f'{x},{y} {w}x{h}\n' for x, y, w, h in screens + windows)


def die_with_parent(sent):
    def prepare():
        ctypes.CDLL(None).prctl(1, sent)  # PR_SET_PDEATHSIG
    return prepare


class Recorder:
    def __init__(self, options):
        self.options = options
        self.state = {'phase': 'choosing' if options.area else 'starting', 'pid': os.getpid(), 'last': read().get('last', ''),
                      'area': options.area, 'output': options.output, 'sound': options.sound, 'microphone': options.microphone,
                      'keys': options.keys, 'clicks': options.clicks, 'region': '',
                      'before': 0, 'since': 0}
        self.child = None
        self.stopped = False
        signal.signal(signal.SIGINT, self.stop)
        signal.signal(signal.SIGTERM, self.stop)
        signal.signal(signal.SIGUSR2, self.pause)

    def say(self, **changes):
        self.state.update(changes)
        write(self.state)

    def tr(self, spanish, english):
        return english if self.options.english else spanish

    def stop(self, *_):
        self.stopped = True
        if self.child and self.child.poll() is None:
            if self.state['phase'] in ('recording', 'paused'):
                self.say(phase='saving')
            self.child.send_signal(signal.SIGINT if self.state['phase'] == 'saving' else signal.SIGTERM)

    def pause(self, *_):
        now = time.time()
        if self.state['phase'] == 'recording':
            self.child.send_signal(signal.SIGUSR2)
            self.say(phase='paused', before=self.state['before'] + now - self.state['since'])
        elif self.state['phase'] == 'paused':
            self.child.send_signal(signal.SIGUSR2)
            self.say(phase='recording', since=now)

    def choose(self):
        command = ['slurp', '-f', '%wx%h+%x+%y', '-w', '2', '-b', '#00000066', '-s', '#00000000']
        if self.options.colour:
            command += ['-c', self.options.colour, '-B', '#ffffff22']
        self.child = subprocess.Popen(command, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True,
                                      preexec_fn=die_with_parent(signal.SIGTERM))
        return self.child.communicate(boxes())[0].strip()

    def command(self, region, video):
        command = ['gpu-screen-recorder', '-w', 'region' if region else self.options.output]
        if region:
            command += ['-region', region]
        # One track with everything, which any player and any site understands.
        heard = [name for name, wanted in (('default_output', self.options.sound), ('default_input', self.options.microphone)) if wanted]
        if heard:
            command += ['-a', '|'.join(heard), '-ac', 'aac']
        return command + ['-f', '60', '-k', 'h264', '-c', 'mp4', '-cursor', 'yes' if self.options.cursor else 'no',
                          '-fallback-cpu-encoding', 'yes', '-exclude-metadata', 'yes', '-o', str(video)]

    def record(self):
        """The saved video, or None if it was cancelled. Raises RuntimeError if it failed."""
        time.sleep(SETTLE)
        region = ''
        if self.options.area:
            region = self.choose()
            if not region or self.stopped:
                return None
            time.sleep(SETTLE)
        if self.stopped:
            return None
        directory = folder()
        directory.mkdir(parents=True, exist_ok=True)
        video = directory / time.strftime('%Y-%m-%d_%H-%M-%S.mp4')
        self.child = subprocess.Popen(self.command(region, video), stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                                      stderr=subprocess.PIPE, text=True, errors='replace', preexec_fn=die_with_parent(signal.SIGINT))
        # Nobody touches the computer while it plays what is recorded: it must not dim or sleep.
        try:
            awake = subprocess.Popen(['systemd-inhibit', '--what=idle:sleep', '--who=Screen recording', '--why=Recording the screen', 'sleep', 'infinity'],
                                     stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                     preexec_fn=die_with_parent(signal.SIGTERM))
        except OSError:
            awake = None
        self.say(phase='recording', since=time.time(), region=region)
        if self.stopped:  # Asked for between the two lines above.
            self.stop()
        problem = ''
        try:
            for line in self.child.stderr:
                if 'error:' in line:
                    problem = line.split('error:', 1)[1].strip()
            code = self.child.wait()
        finally:
            if awake:
                awake.terminate()
                awake.wait()
        if video.exists() and video.stat().st_size:
            return video
        video.unlink(missing_ok=True)
        if self.stopped and not code:
            return None
        raise RuntimeError(problem or f'gpu-screen-recorder: {code}')


def notify(tr, *args):
    """The action that was clicked, if any."""
    try:
        return subprocess.run(['notify-send', '-a', tr('Grabador de pantalla', 'Screen recorder'), *args], capture_output=True, text=True, timeout=600).stdout.strip()
    except (OSError, subprocess.SubprocessError):
        return ''


def reveal(video):
    shown = subprocess.run(['gdbus', 'call', '--session', '--dest', 'org.freedesktop.FileManager1', '--object-path', '/org/freedesktop/FileManager1',
                            '--method', 'org.freedesktop.FileManager1.ShowItems', json.dumps([Path(video).as_uri()]), ''], capture_output=True)
    if shown.returncode:
        subprocess.Popen(['xdg-open', str(Path(video).parent)], start_new_session=True)


def start(options):
    held = lock()
    if held is None:
        return 1
    recorder = Recorder(options)
    tr, video, problem = recorder.tr, None, ''
    recorder.say()
    try:
        video = recorder.record()
    except (OSError, RuntimeError) as error:
        problem = str(error)
    finally:
        write({'phase': 'idle', 'last': str(video or recorder.state['last'])})
        held.close()
        # Only the notification is left, and it can be closed with the session.
        signal.signal(signal.SIGTERM, signal.SIG_DFL)
    if problem:
        notify(tr, '-u', 'critical', '-i', 'dialog-error', tr('No se pudo grabar la pantalla', 'Could not record the screen'), problem)
        return 1
    if video:
        chosen = notify(tr, '-i', 'video-x-generic', '-A', 'view=' + tr('Ver', 'View'), '-A', 'folder=' + tr('Abrir carpeta', 'Open folder'),
                        tr('Grabación guardada', 'Recording saved'), str(video).replace(str(Path.home()), '~', 1))
        if chosen == 'view':
            subprocess.Popen(['xdg-open', str(video)], start_new_session=True)
        elif chosen == 'folder':
            reveal(video)
    return 0


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    commands = parser.add_subparsers(dest='command', required=True)
    begin = commands.add_parser('start')
    begin.add_argument('--output', default='screen')
    begin.add_argument('--colour', default='')
    for flag in ('area', 'sound', 'microphone', 'cursor', 'keys', 'clicks', 'english'):
        begin.add_argument('--' + flag, action='store_true')
    for name in ('stop', 'pause', 'check', 'reveal'):
        commands.add_parser(name)
    options = parser.parse_args()
    if options.command == 'start':
        return start(options)
    if options.command == 'reveal':
        last = read().get('last')
        if last:
            reveal(last)
        return 0
    if repair() or options.command == 'check':
        return 0
    # Somebody holds the lock, so the process of the state is the one that records.
    pid = read().get('pid')
    if isinstance(pid, int):
        os.kill(pid, signal.SIGINT if options.command == 'stop' else signal.SIGUSR2)
    return 0


if __name__ == '__main__':
    sys.exit(main())
