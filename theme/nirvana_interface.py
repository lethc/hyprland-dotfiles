"""Compose the dark variant from Nirvana artwork and original Sevi interface SVGs."""
import configparser
import hashlib
import io
from pathlib import Path
import tarfile
import tempfile

from nirvana_places import apply_places

INTERFACE = 'Nirvana-Interface'
CONTEXTS = {'apps': 'Applications', 'places': 'Places', 'devices': 'Devices',
            'mimetypes': 'MimeTypes'}


def read_index(path):
    index = configparser.ConfigParser(interpolation=None, strict=False)
    index.optionxform = str
    index.read(path)
    return index


def write_index(path, index):
    output = io.StringIO()
    index.write(output, space_around_delimiters=False)
    path.write_text(output.getvalue())


def prepare_interface(themes, archive=None):
    target = themes/INTERFACE
    if (target/'index.theme').is_file():
        return target
    if archive is None:
        base = Path(__file__).resolve().parents[1]
        archive = next((p for p in (base/'assets/icon-themes/sevidde-dark.tar.xz',
                                    base/'interface-icons/sevidde-dark.tar.xz') if p.is_file()), None)
    if archive is None:
        raise FileNotFoundError('Missing bundled SeviDDE-dark interface source')
    archive = Path(archive)
    checksum = archive.with_suffix(archive.suffix+'.sha256')
    if checksum.is_file() and hashlib.sha256(archive.read_bytes()).hexdigest() != checksum.read_text().split()[0]:
        raise ValueError('SeviDDE-dark source checksum mismatch')
    with tempfile.TemporaryDirectory(prefix='.sevi-interface-', dir=themes) as temporary:
        staged = Path(temporary)/INTERFACE
        with tarfile.open(archive) as package:
            package.extractall(staged, filter='data')
        index = read_index(staged/'index.theme')
        index['Icon Theme']['Name'] = INTERFACE
        index['Icon Theme']['Hidden'] = 'true'
        write_index(staged/'index.theme', index)
        for path in staged.rglob('*'):
            if path.is_symlink() and (not path.exists() or not path.resolve().is_relative_to(staged)):
                raise ValueError('Invalid Sevi icon alias: '+str(path))
        (staged/'.nirvana-package').write_text('nirvana-icons 1.0.0\n')
        # The builder can have created an empty directory already.
        if target.exists():
            target.rmdir()
        staged.rename(target)
    return target


def apply_interface(themes, archive=None):
    """Replace dark interface layers, leaving Light and shared artwork untouched.

    Dark deliberately has no Bloom inheritance: missing interface names must
    fall through to Sevi/Adwaita rather than resurrect the old Deepin symbols.
    """
    themes = Path(themes).resolve()
    interface = prepare_interface(themes, archive)
    interface_names = {p.stem for context in ('actions', 'status', 'emblems', 'categories', 'animations')
                       for p in (interface/context).rglob('*') if p.is_file()}
    interface_names.update(p.stem for p in interface.rglob('*')
                           if p.is_file() and ('symbolic' in p.parts or p.stem.endswith('-symbolic')))
    applications = {p.stem for p in (interface/'apps/scalable').glob('*') if p.is_file()}
    # Desktop app IDs must keep the explicitly selected file-manager artwork.
    applications.update(('org.kde.dolphin', 'dolphin', 'file-manager', 'org.gnome.Nautilus'))
    kept = 0
    with tempfile.TemporaryDirectory(prefix='.nirvana-dark-', dir=themes) as temporary:
        stage = Path(temporary)
        for name in ('Nirvana', 'Nirvana-Fallback'):
            (stage/name).symlink_to(themes/name, target_is_directory=True)
        dark = stage/'Nirvana-Dark'
        dark.mkdir()
        directories = set()
        for context in CONTEXTS:
            for source in (themes/'Nirvana'/context).glob('*/*.png'):
                if not source.is_file() or not source.parent.name.isdigit():
                    continue
                name = source.stem
                if name.endswith('-symbolic') or (name in interface_names and not (context == 'apps' and name in applications)):
                    continue
                destination = dark/context/source.parent.name/source.name
                destination.parent.mkdir(parents=True, exist_ok=True)
                # Refer to the final sibling path, independent of staging.
                destination.symlink_to(Path('../../../Nirvana')/context/source.parent.name/source.name)
                directories.add(destination.parent.relative_to(dark).as_posix())
                kept += 1
        index = read_index(themes/'Nirvana-Dark/index.theme')
        # Discard all legacy directories and monochrome/adaptive DCI overrides.
        index.clear()
        index['Icon Theme'] = {'Name': 'Nirvana-Dark', 'Comment': 'Nirvana artwork with SeviDDE-dark interface icons',
                               'Inherits': INTERFACE+',hicolor', 'FollowsColorScheme': 'true',
                               'Directories': ','.join(sorted(directories))}
        for directory in sorted(directories):
            context, size = directory.split('/')
            index[directory] = {'Size': size, 'Type': 'Fixed', 'Context': CONTEXTS[context]}
        write_index(dark/'index.theme', index)
        apply_places(stage, modes=('Dark',))
        (dark/'.nirvana-package').write_text('nirvana-icons 1.0.0\n')
        current = themes/'Nirvana-Dark'
        backup = stage/'previous-dark'
        if current.exists():
            current.rename(backup)
        try:
            dark.rename(current)
        except OSError:
            if backup.exists():
                backup.rename(current)
            raise
    return {'colored_aliases': kept, 'interface': INTERFACE}
