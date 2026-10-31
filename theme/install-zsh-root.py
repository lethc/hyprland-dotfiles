#!/usr/bin/env python3
"""Install a root-owned prompt and append an idempotent root Zsh include."""
import argparse
import os
from pathlib import Path
import re
import shutil
import tempfile
import time

REPO = Path(__file__).resolve().parent.parent
BEGIN = '# BEGIN hypr-kali-root'
END = '# END hypr-kali-root'


def write_atomic(path, text, mode):
    pending = None
    try:
        with tempfile.NamedTemporaryFile(mode='w', dir=path.parent, delete=False) as stream:
            pending = Path(stream.name)
            stream.write(text)
            stream.flush()
            os.fsync(stream.fileno())
        pending.chmod(mode)
        os.replace(pending, path)
    finally:
        if pending:
            pending.unlink(missing_ok=True)


def install(root_home, shared, source, owner=0):
    root_home, shared, source = map(Path, (root_home, shared, source))
    if shared.is_symlink() or root_home.is_symlink():
        raise ValueError('Refusing a symlink for the root home or shared directory')
    text = source.read_text()
    if '_hypr_kali_root_colours' not in text:
        raise ValueError('The source theme does not contain the fixed root palette')
    shared.mkdir(parents=True, exist_ok=True)
    if shared.stat().st_uid != owner:
        raise ValueError('Shared directory has an unexpected owner')
    shared.chmod(0o755)
    root_home.mkdir(parents=True, exist_ok=True, mode=0o700)
    theme = shared / 'kali-prompt.zsh'
    # Replace any old link with an owned regular file, never follow its target.
    write_atomic(theme, text, 0o644)
    target = root_home / '.zshrc'
    previous = ''
    backup = None
    if target.exists() or target.is_symlink():
        # Preserve trusted root configuration. A link to a user's dotfiles must
        # not turn user-writable code into root's startup configuration.
        trusted = not target.is_symlink() and target.stat().st_uid == owner and not target.stat().st_mode & 0o022
        if trusted:
            previous = target.read_text()
        backup = root_home / '.zshrc.before-hypr-kali'
        if not backup.exists() and not backup.is_symlink():
            if target.is_symlink():
                backup.symlink_to(os.readlink(target))
            else:
                shutil.copy2(target, backup)
        elif not trusted:
            backup = root_home / ('.zshrc.before-hypr-kali-' + str(time.time_ns()))
            if target.is_symlink():
                backup.symlink_to(os.readlink(target))
            else:
                shutil.copy2(target, backup)
    if (BEGIN in previous) != (END in previous):
        raise ValueError('Incomplete managed root prompt block; refusing to alter .zshrc')
    previous = re.sub(re.escape(BEGIN) + r'.*?' + re.escape(END) + r'\n?', '', previous, flags=re.S)
    # shlex.quote is also valid for this literal source path in Zsh.
    import shlex
    block = f'''{BEGIN}
# Root-owned copy; independent of user palette/preferences.
if (( $+commands[lsd] )); then
    alias ls='lsd --group-dirs=first'
    alias ll='lsd -lh --group-dirs=first'
else
    alias ls='ls --color=auto'
fi
source {shlex.quote(str(theme))}
# Highlighting must follow the prompt and any previous ZLE widgets.
[[ ! -r /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh ]] || source /usr/share/zsh/plugins/zsh-autosuggestions/zsh-autosuggestions.zsh
[[ ! -r /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]] || source /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
{END}
'''
    write_atomic(target, previous.rstrip() + '\n\n' + block, 0o600)
    return target, backup


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.parse_args()
    if os.geteuid() != 0:
        parser.error('Run with sudo to install the root-owned prompt')
    import pwd
    target, backup = install(Path(pwd.getpwnam('root').pw_dir), '/usr/local/share/hypr-zsh', REPO / 'dots/zsh/kali-prompt.zsh')
    print('Root prompt installed: ' + str(target))
    if backup:
        print('Previous configuration: ' + str(backup))


if __name__ == '__main__':
    main()
