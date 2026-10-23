#!/usr/bin/env bash
# Build a private GTK 2/3 exporter; never install into /usr or change session env.
set -euo pipefail
scripts_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)
revision=8281a2534ef4b0e0f69a0eeb5a812d2cb69beddc
repository=https://github.com/rilian-la-te/vala-panel-appmenu.git
prefix="${XDG_DATA_HOME:-$HOME/.local/share}/quickshell/gtk-appmenu-global"
patch_file="$scripts_dir/gtk-appmenu/local-runtime.patch"
for command in git meson ninja pkg-config cc glib-compile-schemas python3; do
    command -v "$command" >/dev/null || { printf 'Falta: %s\n' "$command" >&2; exit 1; }
done
pkg-config --exists gtk+-2.0 gtk+-3.0 gio-unix-2.0 || {
    printf 'Instala las dependencias: sudo pacman -Syu --needed base-devel git meson ninja gtk2 gtk3\n' >&2
    exit 1
}
if [[ -e "$prefix" ]]; then
    # Never overwrite libraries which a running application may have mapped.
    python3 - "$prefix" "$revision" "$patch_file" <<'PY'
import hashlib, json, sys
from pathlib import Path
prefix, revision, patch = Path(sys.argv[1]), sys.argv[2], Path(sys.argv[3])
manifest = json.loads((prefix / 'package.json').read_text())
assert manifest['revision'] == revision and manifest['patchSha256'] == hashlib.sha256(patch.read_bytes()).hexdigest(), 'Runtime diferente: se conserva sin sobrescribir.'
for version in ('2', '3'):
    assert (prefix / f'lib/gtk-{version}.0/modules/libappmenu-gtk-module.so').is_file()
assert (prefix / 'share/glib-2.0/schemas/gschemas.compiled').is_file()
print('Runtime GTK 2/3 ya instalado:', prefix)
PY
    exit
fi
build_dir=$(mktemp -d "${TMPDIR:-/tmp}/quickshell-appmenu.XXXXXXXX")
trap 'rm -rf -- "$build_dir"' EXIT
git init -q "$build_dir/source"
git -C "$build_dir/source" remote add origin "$repository"
git -C "$build_dir/source" fetch --depth=1 origin "$revision"
git -C "$build_dir/source" checkout -q --detach FETCH_HEAD
[[ $(git -C "$build_dir/source" rev-parse HEAD) == "$revision" ]]
git -C "$build_dir/source" apply "$patch_file"
meson setup "$build_dir/build" "$build_dir/source/subprojects/appmenu-gtk-module" \
    --prefix="$prefix" --libdir=lib -Dgtk=2,3 -Dtests=false -Dgtk_doc=false -Dwayland=false
meson compile -C "$build_dir/build"
DESTDIR="$build_dir/dest" meson install -C "$build_dir/build"
glib-compile-schemas "$build_dir/dest$prefix/share/glib-2.0/schemas"
python3 - "$build_dir/dest$prefix" "$prefix" "$revision" "$repository" "$patch_file" <<'PY'
import hashlib, json, shutil, sys
from pathlib import Path
source, prefix, revision, repository, patch = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3], sys.argv[4], Path(sys.argv[5])
shutil.copy2(patch, source / 'local-runtime.patch')
(source / 'package.json').write_text(json.dumps(dict(revision=revision, source=repository,
    patchSha256=hashlib.sha256(patch.read_bytes()).hexdigest(), gtk=['2','3']), indent=2) + '\n')
prefix.parent.mkdir(parents=True, exist_ok=True)
shutil.copytree(source, prefix, symlinks=True)
print('Runtime instalado:', prefix)
PY
