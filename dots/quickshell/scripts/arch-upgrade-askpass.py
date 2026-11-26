#!/usr/bin/env python3
"""sudo askpass helper for arch-upgrade.py.

sudo runs this program (SUDO_ASKPASS) and reads the password from its stdout.
It asks the upgrade runner over the private socket named in
QS_UPGRADE_ASKPASS_SOCKET; the runner asks Quickshell. Exit status 1 means
cancelled, which makes sudo give up without running anything.
"""
import json
import os
import socket
import sys


def main():
    path = os.environ.get("QS_UPGRADE_ASKPASS_SOCKET")
    if not path:
        return 1
    request = {"ppid": os.getppid(), "prompt": sys.argv[1] if len(sys.argv) > 1 else ""}
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as connection:
            connection.connect(path)
            connection.sendall((json.dumps(request) + "\n").encode())
            data = b""
            while not data.endswith(b"\n"):
                chunk = connection.recv(4096)
                if not chunk:
                    return 1
                data += chunk
        reply = json.loads(data)
    except (OSError, ValueError):
        return 1
    password = reply.get("password") if isinstance(reply, dict) else None
    if not isinstance(password, str):
        return 1
    sys.stdout.write(password + "\n")
    sys.stdout.flush()
    return 0


if __name__ == "__main__":
    sys.exit(main())
