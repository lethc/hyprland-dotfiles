"""Global application menus: Canonical registrar + focused-process DBusMenu bridge.

JSON lines on stdin/stdout, owned by one Quickshell Process. No GTK/Qt environment
changes in the bridge. GTK exporters use the companion GMenu/GAction adapter.
Wayland lacks a universal window/menu association: only unambiguous
menus from the focused process are used. Tray menus are never guessed as app menus.
"""
import concurrent.futures
import json
import signal
import subprocess
import sys
import time
import xml.etree.ElementTree as ET

from gi.repository import Gio, GLib, GLibUnix

BUS = 'org.freedesktop.DBus'
BUS_PATH = '/org/freedesktop/DBus'
REGISTRAR = 'com.canonical.AppMenu.Registrar'
REG_PATH = '/com/canonical/AppMenu/Registrar'
MENU = 'com.canonical.dbusmenu'
XML = '''<node><interface name="com.canonical.AppMenu.Registrar">
<method name="RegisterWindow"><arg type="u" direction="in"/><arg type="o" direction="in"/></method>
<method name="UnregisterWindow"><arg type="u" direction="in"/></method>
<method name="GetMenuForWindow"><arg type="u" direction="in"/><arg type="s" direction="out"/><arg type="o" direction="out"/></method>
<method name="GetMenus"><arg type="a(uso)" direction="out"/></method>
<signal name="WindowRegistered"><arg type="u"/><arg type="s"/><arg type="o"/></signal>
<signal name="WindowUnregistered"><arg type="u"/></signal>
</interface></node>'''


def unpack(value):
    if isinstance(value, GLib.Variant):
        return unpack(value.unpack())
    if isinstance(value, dict):
        return {k: unpack(v) for k, v in value.items()}
    if isinstance(value, (tuple, list)):
        return [unpack(v) for v in value]
    return value


def clean_label(label):
    # DBusMenu uses underscores; some Qt exporters retain ampersands.
    for marker in ('_', '&'):
        label = label.replace(marker * 2, '\0').replace(marker, '').replace('\0', marker)
    return label


def tidy_separators(items):
    """Collapse separators as QMenu does: none first, last or twice in a row.

    Qt exports every separator even when the entries between them are hidden (Dolphin's Edit
    menu has four in a row without a selection); only the app's own QMenu hides them.
    """
    result = []
    for item in items:
        if item['separator'] and (not result or result[-1]['separator']):
            continue
        result.append(item)
    while result and result[-1]['separator']:
        result.pop()
    return result


def parse_layout(layout):
    """Keep only visible exported items; preserve ids and action state."""
    ident, props, children = unpack(layout)
    return {'id': ident, 'label': clean_label(props.get('label', '')),
            'enabled': props.get('enabled', True), 'visible': props.get('visible', True),
            'separator': props.get('type') == 'separator',
            'toggle': props.get('toggle-type', ''), 'checked': props.get('toggle-state', 0) == 1,
            'icon': props.get('icon-name', ''),
            'shortcut': ' / '.join('+'.join(keys) for keys in props.get('shortcut', [])),
            'submenu': props.get('children-display') == 'submenu' or bool(children),
            'children': tidy_separators([item for child in children if (item := parse_layout(child))['visible']])}


def index_items(root):
    result = {root['id']: root}
    for child in root['children']:
        result.update(index_items(child))
    return result


class Bridge:
    def __init__(self):
        self.bus = Gio.bus_get_sync(Gio.BusType.SESSION, None)
        self.loop = GLib.MainLoop()
        self.pool = concurrent.futures.ThreadPoolExecutor(max_workers=1)
        self.registry = {}
        self.context = {'address': '', 'pid': 0}
        self.generation = 0
        self.token = 0
        self.endpoint = None
        self.gtk_menu = None
        self.root = None
        self.items = {}
        self.scanning = False
        self.pending_scan = False
        self.refresh_id = 0
        self.registrar_owned = False
        self.error = ''
        self.subscription = 0
        self.bus.register_object(REG_PATH, Gio.DBusNodeInfo.new_for_xml(XML).interfaces[0], self.method, None, None)
        self.owner_id = Gio.bus_own_name_on_connection(self.bus, REGISTRAR, Gio.BusNameOwnerFlags.NONE, self.acquired, self.lost)
        self.bus.signal_subscribe(BUS, BUS, 'NameOwnerChanged', BUS_PATH, None, Gio.DBusSignalFlags.NONE, self.owner_changed)
        GLib.io_add_watch(sys.stdin, GLib.IO_IN | GLib.IO_HUP | GLib.IO_ERR, self.read_input)
        GLib.timeout_add_seconds(3, self.retry)
        for sig in (signal.SIGTERM, signal.SIGINT):
            GLibUnix.signal_add(GLib.PRIORITY_DEFAULT, sig, self.quit)

    def sync(self, service, path, interface, method, args=None):
        return self.bus.call_sync(service, path, interface, method, args, None, Gio.DBusCallFlags.NO_AUTO_START, 600, None).unpack()

    def acquired(self, *_):
        self.registrar_owned = True
        self.emit()
        self.discover()

    def lost(self, *_):
        # Another desktop may already own the registrar. Never replace it.
        self.registrar_owned = False
        self.emit()

    def emit(self):
        print(json.dumps({'ready': True, 'registrar': self.registrar_owned,
                          'address': self.context['address'], 'pid': self.context['pid'],
                          'token': self.token, 'error': self.error,
                          'backend': ('gtk' if self.gtk_menu else 'dbusmenu') if self.endpoint else '',
                          'available': bool(self.root and self.root['children']),
                          'items': self.root['children'] if self.root else []}, ensure_ascii=False), flush=True)

    def reset(self):
        self.token += 1
        if getattr(self, 'gtk_menu', None):
            self.gtk_menu.close()
            self.gtk_menu = None
        if self.subscription:
            self.bus.signal_unsubscribe(self.subscription)
            self.subscription = 0
        self.endpoint = None
        self.root = None
        self.items = {}
        self.error = ''
        self.emit()

    def method(self, connection, sender, path, interface, method, args, invocation):
        values = args.unpack()
        if method == 'RegisterWindow':
            wid, menu_path = values
            self.registry[(sender, wid)] = menu_path
            invocation.return_value(None)
            self.bus.emit_signal(None, REG_PATH, REGISTRAR, 'WindowRegistered', GLib.Variant('(uso)', (wid, sender, menu_path)))
            self.discover()
        elif method == 'UnregisterWindow':
            self.registry.pop((sender, values[0]), None)
            invocation.return_value(None)
            self.bus.emit_signal(None, REG_PATH, REGISTRAR, 'WindowUnregistered', GLib.Variant('(u)', (values[0],)))
            self.discover()
        elif method == 'GetMenuForWindow':
            found = [(s, p) for (s, wid), p in self.registry.items() if wid == values[0]]
            invocation.return_value(GLib.Variant('(so)', found[0] if len(found) == 1 else ('', '/')))
        elif method == 'GetMenus':
            invocation.return_value(GLib.Variant('(a(uso))', ([(wid, s, p) for (s, wid), p in self.registry.items()],)))

    def owner_changed(self, connection, sender, path, interface, member, args):
        name, old, new = args.unpack()
        if old and not new:
            self.registry = {key: value for key, value in self.registry.items() if key[0] != name}
            if self.endpoint and self.endpoint[0] == name:
                self.reset()
                self.discover()

    def read_input(self, source, condition):
        if condition & (GLib.IO_HUP | GLib.IO_ERR):
            return self.quit()
        # Use an unbuffered fd watch: TextIO can buffer multiple commands beyond
        # GLib's readiness notification, leaving focus updates stuck in memory.
        import os
        self.input_buffer = getattr(self, 'input_buffer', b'') + os.read(sys.stdin.fileno(), 65536)
        if not self.input_buffer:
            return self.quit()
        while b'\n' in self.input_buffer:
            raw, self.input_buffer = self.input_buffer.split(b'\n', 1)
            try:
                self.command(json.loads(raw))
            except (ValueError, KeyError, TypeError) as exc:
                self.error = str(exc)
                self.emit()
        return True

    def command(self, request):
        action = request.get('action')
        if action == 'focus':
            context = {'address': str(request.get('address', '')), 'pid': int(request.get('pid', 0))}
            if context != self.context:
                self.context = context
                self.generation += 1
                self.reset()
                self.discover()
        elif action in ('open', 'close', 'trigger') and request.get('token') == self.token and request.get('address') == self.context['address']:
            item = self.items.get(int(request.get('id', -1)))
            if not item or not item['enabled'] or item['separator'] or not self.endpoint:
                return
            if action in ('open', 'close') and getattr(self, 'gtk_menu', None):
                self.gtk_menu.request(action, item['id'])
            elif action == 'open':
                self.call_menu('AboutToShow', GLib.Variant('(i)', (item['id'],)), refresh=True)
                self.event(item['id'], 'opened')
            elif action == 'close':
                self.event(item['id'], 'closed')
            elif not item['submenu']:
                # A stale popup must never execute an action in a different app.
                try:
                    active = json.loads(subprocess.check_output(['hyprctl', '-j', 'activewindow'], timeout=1, text=True))
                except (subprocess.SubprocessError, ValueError):
                    return
                if active.get('address') == self.context['address'] and active.get('pid') == self.context['pid']:
                    if getattr(self, 'gtk_menu', None):
                        self.gtk_menu.request('trigger', item['id'])
                    else:
                        self.event(item['id'], 'clicked')

    def event(self, ident, name):
        self.call_menu('Event', GLib.Variant('(isvu)', (ident, name, GLib.Variant('i', 0), int(time.time() * 1000) & 0xffffffff)))

    def call_menu(self, method, args, refresh=False):
        if not self.endpoint:
            return
        endpoint, token = self.endpoint, self.token
        def done(connection, result):
            try:
                connection.call_finish(result)
                if refresh and token == self.token:
                    self.schedule_layout()
            except GLib.Error:
                if token == self.token:
                    self.schedule_layout()
        self.bus.call(endpoint[0], endpoint[1], MENU, method, args, None, Gio.DBusCallFlags.NO_AUTO_START, 1200, None, done)

    def discover(self):
        if self.context['pid'] <= 0:
            return
        if self.scanning:
            self.pending_scan = True
            return
        self.scanning = True
        generation, pid, registry = self.generation, self.context['pid'], dict(self.registry)
        future = self.pool.submit(self.find_endpoints, pid, registry)
        future.add_done_callback(lambda result: GLib.idle_add(self.discovered, generation, result))

    def find_endpoints(self, pid, registry):
        """Scan only the focused process and only menubar paths, never tray paths."""
        names = self.sync(BUS, BUS_PATH, BUS, 'ListNames')[0]
        connections = []
        for name in names:
            if not name.startswith(':'):
                continue
            try:
                owner_pid = self.sync(BUS, BUS_PATH, BUS, 'GetConnectionUnixProcessID', GLib.Variant('(s)', (name,)))[0]
                if owner_pid == pid:
                    connections.append(name)
            except GLib.Error:
                continue
        found = {(sender, path) for (sender, _), path in registry.items() if sender in connections}
        # If another registrar owns the name, consume its registrations too.
        try:
            for _, sender, path in self.sync(REGISTRAR, REG_PATH, REGISTRAR, 'GetMenus')[0]:
                if sender in connections:
                    found.add((sender, path))
        except GLib.Error:
            pass
        for sender in connections:
            for base in ('/MenuBar', '/com/canonical/menu'):
                try:
                    node = ET.fromstring(self.sync(sender, base, 'org.freedesktop.DBus.Introspectable', 'Introspect')[0])
                    if any(i.get('name') == MENU for i in node.findall('interface')):
                        found.add((sender, base))
                    for child in node.findall('node'):
                        path = base + '/' + child.get('name', '')
                        sub = ET.fromstring(self.sync(sender, path, 'org.freedesktop.DBus.Introspectable', 'Introspect')[0])
                        if any(i.get('name') == MENU for i in sub.findall('interface')):
                            found.add((sender, path))
                except (GLib.Error, ET.ParseError):
                    continue
        if not found:
            from global_menu_gtk import find_endpoints, nonempty_endpoints
            found = nonempty_endpoints(find_endpoints(self.sync, connections, names))
        return found

    def discovered(self, generation, result):
        self.scanning = False
        if generation == self.generation:
            try:
                endpoints = result.result()
            except Exception as exc:
                self.error = str(exc)
                endpoints = set()
            # Multiple native Wayland windows cannot safely be disambiguated by
            # PID. Refuse to guess instead of executing another window's menu.
            selected = next(iter(endpoints)) if len(endpoints) == 1 else None
            if selected != self.endpoint:
                self.reset()
                self.endpoint = selected
                if selected and len(selected) > 2 and selected[2] == 'gtk':
                    from global_menu_gtk import GtkMenu
                    self.gtk_menu = GtkMenu(self.bus, selected, self.schedule_layout)
                elif selected:
                    self.subscription = self.bus.signal_subscribe(selected[0], MENU, None, selected[1], None, Gio.DBusSignalFlags.NONE, self.menu_signal)
            if len(endpoints) > 1:
                self.error = 'Varios menús del mismo proceso: asociación de ventana no disponible.'
            if selected:
                self.schedule_layout()
            else:
                self.emit()
        if self.pending_scan:
            self.pending_scan = False
            self.discover()
        return False

    def menu_signal(self, *args):
        self.schedule_layout()

    def schedule_layout(self):
        if not self.refresh_id:
            self.refresh_id = GLib.timeout_add(60, self.load_layout)

    def load_layout(self):
        self.refresh_id = 0
        if not self.endpoint:
            return False
        if self.gtk_menu:
            self.root = self.gtk_menu.tree()
            self.items = index_items(self.root)
            self.error = ''
            self.emit()
            return False
        endpoint, token = self.endpoint, self.token
        def done(connection, result):
            if token != self.token:
                return
            try:
                _, layout = connection.call_finish(result).unpack()
                self.root = parse_layout(layout)
                self.items = index_items(self.root)
                self.error = ''
                self.emit()
            except (GLib.Error, ValueError, TypeError) as exc:
                self.error = str(exc)
                self.root = None
                self.items = {}
                self.emit()
        self.bus.call(endpoint[0], endpoint[1], MENU, 'GetLayout', GLib.Variant('(iias)', (0, -1, [])), None, Gio.DBusCallFlags.NO_AUTO_START, 1500, None, done)
        return False

    def retry(self):
        if not self.endpoint:
            self.discover()
        return True

    def quit(self):
        Gio.bus_unown_name(self.owner_id)
        self.pool.shutdown(wait=False, cancel_futures=True)
        self.loop.quit()
        return False

    def run(self):
        self.emit()
        self.loop.run()


if __name__ == '__main__':
    try:
        Bridge().run()
    except BrokenPipeError:
        pass
