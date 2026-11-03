"""Compose both variants from Nirvana artwork and original Sevi interface SVGs."""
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


def apply_light_overlay(theme, archive=None):
    """Use the original light Sevi artwork, retaining native KDE palette CSS."""
    if archive is None:
        base = Path(__file__).resolve().parents[1]
        archive = next((p for p in (base/'assets/icon-themes/sevidde-light.tar.xz',
                                    base/'interface-icons/sevidde-light.tar.xz') if p.is_file()), None)
    if archive is None:
        raise FileNotFoundError('Missing bundled SeviDDE light interface source')
    archive = Path(archive)
    checksum = archive.with_suffix(archive.suffix+'.sha256')
    if checksum.is_file() and hashlib.sha256(archive.read_bytes()).hexdigest() != checksum.read_text().split()[0]:
        raise ValueError('SeviDDE light source checksum mismatch')
    from nirvana_dark import write_override
    with tempfile.TemporaryDirectory(prefix='.sevi-light-', dir=theme.parent) as temporary:
        source = Path(temporary)
        with tarfile.open(archive) as package:
            package.extractall(source, filter='data')
        for path in source.rglob('*'):
            if path.is_symlink() and (not path.exists() or not path.resolve().is_relative_to(source)):
                raise ValueError('Invalid light Sevi alias: '+str(path))
            if path.is_file() and path.suffix in ('.svg', '.png', '.xpm'):
                write_override(theme/path.relative_to(source), path.read_bytes())
        index = read_index(theme/'index.theme')
        original = read_index(source/'index.theme')
        directories = index['Icon Theme']['Directories'].split(',')
        for section in original.sections():
            if section == 'Icon Theme' or not (theme/section).is_dir():
                continue
            if section not in directories:
                directories.append(section)
                index[section] = dict(original[section])
        index['Icon Theme']['Directories'] = ','.join(filter(None, directories))
        write_index(theme/'index.theme', index)


def apply_interface(themes, archive=None, light_archive=None, modes=('Light', 'Dark')):
    """Use Sevi UI in both modes while retaining Nirvana artwork and Deepin places.

    Neither variant inherits Bloom UI; shared original artwork stays untouched.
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
    for mode in modes:
        if mode not in ('Light', 'Dark'):
            raise ValueError('Invalid icon mode: '+mode)
        with tempfile.TemporaryDirectory(prefix='.nirvana-interface-', dir=themes) as temporary:
            stage = Path(temporary)
            for name in ('Nirvana', 'Nirvana-Fallback'):
                (stage/name).symlink_to(themes/name, target_is_directory=True)
            variant = stage/('Nirvana-'+mode)
            variant.mkdir()
            directories = set()
            for context in CONTEXTS:
                for source in (themes/'Nirvana'/context).glob('*/*.png'):
                    if not source.is_file() or not source.parent.name.isdigit():
                        continue
                    name = source.stem
                    if name.endswith('-symbolic') or (name in interface_names and not (context == 'apps' and name in applications)):
                        continue
                    destination = variant/context/source.parent.name/source.name
                    destination.parent.mkdir(parents=True, exist_ok=True)
                    # Refer to the final sibling path, independent of staging.
                    destination.symlink_to(Path('../../../Nirvana')/context/source.parent.name/source.name)
                    directories.add(destination.parent.relative_to(variant).as_posix())
                    kept += 1
            # Discard all legacy directories and monochrome/adaptive DCI overrides.
            index = configparser.ConfigParser(interpolation=None)
            index.optionxform = str
            index['Icon Theme'] = {'Name': 'Nirvana-'+mode, 'Comment': 'Nirvana artwork with Sevi interface icons',
                                   'Inherits': INTERFACE+',hicolor', 'FollowsColorScheme': 'true',
                                   'Directories': ','.join(sorted(directories))}
            for directory in sorted(directories):
                context, size = directory.split('/')
                index[directory] = {'Size': size, 'Type': 'Fixed', 'Context': CONTEXTS[context]}
            write_index(variant/'index.theme', index)
            if mode == 'Light':
                apply_light_overlay(variant, light_archive)
            apply_places(stage, modes=(mode,))
            (variant/'.nirvana-package').write_text('nirvana-icons 1.0.0\n')
            current = themes/('Nirvana-'+mode)
            backup = stage/'previous-variant'
            if current.exists():
                current.rename(backup)
            try:
                variant.rename(current)
            except OSError:
                if backup.exists():
                    backup.rename(current)
                raise
    from nirvana_apps import apply_app_aliases
    app_aliases = apply_app_aliases(themes)
    return {'colored_aliases': kept, 'interface': INTERFACE, 'app_aliases': app_aliases}
