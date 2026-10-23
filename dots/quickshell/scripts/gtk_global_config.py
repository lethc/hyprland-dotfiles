"""GTK settings activation, without global linker or schema environment overrides."""
import re
from pathlib import Path


def modules_setting(text, module, enable=True, gtk2=False):
    """Keep unrelated modules, keys, comments and theme substitutions intact."""
    lines = text.splitlines()
    pattern = re.compile(r'^\s*gtk-modules\s*=\s*(.*?)\s*$')
    found = False
    for i, line in enumerate(lines):
        match = pattern.match(line)
        if not match:
            continue
        found = True
        value = match[1].strip('"')
        modules = [x for x in value.split(':') if x and x != str(module)]
        # Replace a previous global appmenu exporter to avoid double injection.
        if enable:
            modules = [x for x in modules if 'appmenu-gtk-module' not in x]
            modules.append(str(module))
        value = ':'.join(modules)
        lines[i] = 'gtk-modules=' + ('"' + value + '"' if gtk2 else value)
    if enable and not found:
        value = str(module)
        setting = 'gtk-modules=' + ('"' + value + '"' if gtk2 else value)
        if gtk2:
            lines.append(setting)
        else:
            section = next((i for i, line in enumerate(lines) if line.strip() == '[Settings]'), None)
            if section is None:
                lines += ['[Settings]', setting]
            else:
                lines.insert(section + 1, setting)
    return '\n'.join(lines) + '\n'


def configuration(home, config, prefix):
    gtk3 = prefix / 'lib/gtk-3.0/modules/libappmenu-gtk-module.so'
    gtk2 = prefix / 'lib/gtk-2.0/modules/libappmenu-gtk-module.so'
    paths = [(config / 'gtk-3.0/settings.ini', gtk3, False),
             (home / '.gtkrc-2.0', gtk2, True)]
    template = config / 'hypr/theme/templates/gtk3-settings.ini'
    if template.is_file():
        paths.append((template, gtk3, False))
    # Resolve theme-manager links and back up the actual generated file.
    return [(p.resolve(), m, is2) for p, m, is2 in paths]
