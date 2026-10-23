#!/usr/bin/env python3
"""Call pw-volume only when WirePlumber has a usable default audio sink.

Quickshell retries status every second. Keep pw-volume's JSON and volume scale.
"""
import subprocess
import sys


def main():
    args = sys.argv[1:]
    if not (args == ['status'] or args == ['mute', 'toggle'] or
            (len(args) == 2 and args[0] == 'change')):
        return 2
    try:
        ready = subprocess.run(
            ['wpctl', 'get-volume', '@DEFAULT_AUDIO_SINK@'],
            capture_output=True, timeout=2, check=False,
        )
        if ready.returncode != 0 or not ready.stdout.strip():
            return 0  # No sink yet: don't start pw-volume; status remains unavailable.
        result = subprocess.run(['pw-volume', *args], capture_output=True,
                                timeout=3, check=False)
        if result.returncode == 0:
            sys.stdout.buffer.write(result.stdout)
        elif result.stderr:
            sys.stderr.buffer.write(result.stderr)
        return 0 if result.returncode == 0 else 1
    except (FileNotFoundError, subprocess.TimeoutExpired) as error:
        print(f'audio-command: {error}', file=sys.stderr)
        return 1


if __name__ == '__main__':
    sys.exit(main())
