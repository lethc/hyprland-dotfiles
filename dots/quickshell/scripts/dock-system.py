"""Read dock metadata or open standard XDG folders and Dolphin Trash."""
import json
import os
from pathlib import Path
import subprocess
import sys


USER_DIRS = {
    "downloads": ("DOWNLOAD", "Downloads"),
    "desktop": ("DESKTOP", "Desktop"),
    "documents": ("DOCUMENTS", "Documents"),
    "pictures": ("PICTURES", "Pictures"),
    "music": ("MUSIC", "Music"),
    "videos": ("VIDEOS", "Videos"),
    "templates": ("TEMPLATES", "Templates"),
    "public": ("PUBLICSHARE", "Public"),
}


def user_directory(action):
    if action == "home":
        return str(Path.home())
    key, fallback = USER_DIRS[action]
    try:
        result = subprocess.run(["xdg-user-dir", key], capture_output=True,
                                text=True, timeout=2, check=True)
        value = result.stdout.strip()
        path = Path(value).expanduser()
        # Pointing a directory at $HOME is how XDG disables it; prefer the
        # conventional folder over showing the whole home under its name.
        if value and path.is_absolute() and path != Path.home():
            return str(path)
    except (OSError, subprocess.SubprocessError):
        pass
    return str(Path.home() / fallback)


def downloads():
    return user_directory("downloads")


def open_folder(action):
    # KIO's virtual trash is a Dolphin location, not a browser URL.
    if action == "trash":
        command = ["dolphin", "trash:/"]
    elif action == "downloads":
        command = ["xdg-open", downloads()]
    elif action == "home" or action in USER_DIRS:
        command = ["xdg-open", user_directory(action)]
    else:
        raise ValueError("Carpeta del dock desconocida.")
    subprocess.Popen(command, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL,
                     stderr=subprocess.DEVNULL, start_new_session=True)


def main():
    action = sys.argv[1] if len(sys.argv) > 1 else "status"
    if action in USER_DIRS or action in ("home", "trash"):
        open_folder(action)
        return
    if action != "status":
        raise ValueError("Acción del dock desconocida.")
    trash = Path(os.environ.get("XDG_DATA_HOME") or Path.home() / ".local/share") / "Trash/files"
    try:
        count = sum(1 for _ in trash.iterdir())
    except OSError:
        count = 0
    print(json.dumps({"downloads": downloads(), "trashCount": count}))


if __name__ == "__main__":
    main()
