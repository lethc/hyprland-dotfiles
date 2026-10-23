"""GTK GMenu/GAction adapter. Only inspect connections of the focused process.

Gio owns the org.gtk.Menus subscription protocol, including lazy submenu groups.
No GTK libraries are loaded in the Quickshell bridge and no X11 fallback is used.
"""
import xml.etree.ElementTree as ET

from gi.repository import Gio, GLib

MENUS = 'org.gtk.Menus'
ACTIONS = 'org.gtk.Actions'


def application_roots(sync, owner):
    """Non-unique GtkApplication instances need not own an application bus name."""
    pending, visited, found = [('/', 0)], set(), set()
    while pending and len(visited) < 32:
        path, depth = pending.pop()
        if path in visited:
            continue
        visited.add(path)
        try:
            node = ET.fromstring(sync(owner, path, 'org.freedesktop.DBus.Introspectable', 'Introspect')[0])
        except (GLib.Error, ET.ParseError):
            continue
        interfaces = {i.get('name') for i in node.findall('interface')}
        if 'org.gtk.Application' in interfaces:
            found.add(path)
            continue
        # Only descend namespace containers; do not inspect tray/service internals.
        if depth >= 6 or interfaces - {'org.freedesktop.DBus.Introspectable', 'org.freedesktop.DBus.Peer', 'org.freedesktop.DBus.Properties'}:
            continue
        for child in node.findall('node'):
            name = child.get('name', '')
            if name and '/' not in name and name not in ('.', '..'):
                pending.append((path.rstrip('/') + '/' + name, depth + 1))
    return found


def find_endpoints(sync, connections, names):
    """Return (owner, menu, 'gtk', app, window, document) for unambiguous menus."""
    roots = {owner: {'/org/appmenu/gtk/window'} for owner in connections}
    for name in names:
        if name.startswith(':') or name.startswith('org.freedesktop.'):
            continue
        try:
            owner = sync('org.freedesktop.DBus', '/org/freedesktop/DBus',
                         'org.freedesktop.DBus', 'GetNameOwner', GLib.Variant('(s)', (name,)))[0]
        except GLib.Error:
            continue
        if owner in roots:
            roots[owner].add('/' + name.replace('.', '/').replace('-', '_'))
    found = set()
    for owner, bases in roots.items():
        bases.update(application_roots(sync, owner))
        for base in bases:
            pending, visited, menus, actions = [base], set(), [], set()
            while pending and len(visited) < 64:
                path = pending.pop()
                if path in visited:
                    continue
                visited.add(path)
                try:
                    node = ET.fromstring(sync(owner, path, 'org.freedesktop.DBus.Introspectable', 'Introspect')[0])
                except (GLib.Error, ET.ParseError):
                    continue
                interfaces = {i.get('name') for i in node.findall('interface')}
                legacy = base == '/org/appmenu/gtk/window' and path.removeprefix(base + '/').isdigit()
                if MENUS in interfaces and ('/menus/menubar' in path or legacy):
                    menus.append(path)
                if ACTIONS in interfaces:
                    actions.add(path)
                for child in node.findall('node'):
                    name = child.get('name', '')
                    if not name or '/' in name or name in ('.', '..'):
                        continue
                    # Never crawl tray paths or unrelated objects in the process.
                    if path == base and name not in ('menus', 'window', 'document') and not (base == '/org/appmenu/gtk/window' and name.isdigit()):
                        continue
                    pending.append(path + '/' + name)
            windows = sorted(p for p in actions if p.startswith(base + '/window/'))
            documents = sorted(p for p in actions if p.startswith(base + '/document/'))
            if menus and (len(windows) > 1 or len(documents) > 1):
                raise ValueError('GTK: varias ventanas o documentos del mismo proceso; no se puede asociar el menú con seguridad.')
            for path in menus:
                found.add((owner, path, 'gtk', base if base in actions else '',
                           windows[0] if windows else '', documents[0] if documents else ''))
    return found


def nonempty_endpoints(endpoints):
    """Ignore auxiliary GtkWindows without menu items; keep real ambiguity.

    Start subscribes to a GMenu group. Use a private bus connection so closing
    this probe cannot cancel the live GtkMenu/Gio subscriptions on the bridge.
    An endpoint that cannot be inspected remains a candidate: fail closed.
    """
    if len(endpoints) < 2:
        return endpoints
    try:
        bus = Gio.DBusConnection.new_for_address_sync(
            Gio.dbus_address_get_for_bus_sync(Gio.BusType.SESSION, None),
            Gio.DBusConnectionFlags.AUTHENTICATION_CLIENT | Gio.DBusConnectionFlags.MESSAGE_BUS_CONNECTION,
            None, None)
    except GLib.Error:
        return endpoints
    found = set()
    try:
        for endpoint in endpoints:
            owner, path = endpoint[:2]
            try:
                groups = bus.call_sync(owner, path, MENUS, 'Start', GLib.Variant('(au)', ([0],)),
                                       GLib.VariantType.new('(a(uuaa{sv}))'),
                                       Gio.DBusCallFlags.NO_AUTO_START, 600, None).unpack()[0]
                if any(group == 0 and items for group, _, items in groups):
                    found.add(endpoint)
            except GLib.Error:
                found.add(endpoint)
    finally:
        bus.close_sync(None)
    return found


def clean_label(label):
    return label.replace('__', '\0').replace('_', '').replace('\0', '_')


class GtkMenu:
    def __init__(self, bus, endpoint, changed):
        self.closed = False
        self.changed = changed
        self.handlers = []
        self.models = set()
        self.groups = {}
        self.ids = {}
        self.actions = {}
        self.next_id = 1
        owner, path, _, app, window, document = endpoint
        self.model = Gio.DBusMenuModel.get(bus, owner, path)
        for prefix, location in [('app', app), ('win', window), ('doc', document), ('unity', path)]:
            if not location:
                continue
            group = Gio.DBusActionGroup.get(bus, owner, location)
            self.groups[prefix] = group
            for signal in ('action-added', 'action-removed', 'action-enabled-changed', 'action-state-changed'):
                self.handlers.append((group, group.connect(signal, self.notify)))
            group.list_actions()  # Starts the asynchronous org.gtk.Actions subscription.
        self.watch(self.model)

    def notify(self, *_):
        if not self.closed:
            self.changed()

    def watch(self, model):
        if model not in self.models:
            self.models.add(model)
            self.handlers.append((model, model.connect('items-changed', self.notify)))
        model.get_n_items()  # GDBusMenuModel subscribes lazily.

    def close(self):
        self.closed = True
        for obj, handler in self.handlers:
            obj.disconnect(handler)
        self.handlers.clear()
        self.models.clear()
        self.actions.clear()
        self.groups.clear()

    def resolve(self, detailed):
        prefix, dot, name = detailed.partition('.')
        group = self.groups.get(prefix)
        if dot and group and group.has_action(name):
            return group, name
        return None, ''

    def ident(self, key):
        if key not in self.ids:
            self.ids[key] = self.next_id
            self.next_id += 1
        return self.ids[key]

    def item(self, key, label='', **properties):
        return dict(id=self.ident(key), label=label, enabled=True, visible=True,
                    separator=False, toggle='', checked=False, icon='', shortcut='',
                    submenu=False, children=[], **properties)

    @staticmethod
    def attributes(model, index):
        attributes = {}
        iterator = model.iterate_item_attributes(index)
        while True:
            ok, name, value = iterator.get_next()
            if not ok:
                return attributes
            attributes[name] = value

    def tree(self):
        self.actions = {}
        children = self.read(self.model, (), set(), 0)
        return dict(id=0, children=children)

    def read(self, model, trail, ancestors, depth):
        if depth > 24 or model in ancestors:
            return []
        self.watch(model)
        result = []
        for index in range(min(model.get_n_items(), 4096)):
            attrs = self.attributes(model, index)
            value = lambda key, default='': attrs[key].unpack() if key in attrs else default
            label, action = clean_label(value('label')), value('action')
            target = attrs.get('target')
            key = trail + (index, label, action, target.print_(True) if target is not None else '')
            section = model.get_item_link(index, Gio.MENU_LINK_SECTION)
            if section is not None:
                children = self.read(section, key, ancestors | {model}, depth + 1)
                if not children:
                    continue
                if result and not result[-1]['separator']:
                    separator = self.item(key + ('separator',))
                    separator.update(separator=True, enabled=False)
                    result.append(separator)
                if label:
                    heading = self.item(key + ('heading',), label)
                    heading['enabled'] = False
                    result.append(heading)
                result.extend(children)
                continue
            submenu = model.get_item_link(index, Gio.MENU_LINK_SUBMENU)
            group, name = self.resolve(action)
            enabled = group.get_action_enabled(name) if group else not action
            if (value('hidden-when') == 'action-disabled' and not enabled or
                    value('hidden-when') == 'action-missing' and action and not group):
                continue
            item = self.item(key, label)
            item['enabled'] = bool(enabled)
            item['shortcut'] = value('accel')
            if 'icon' in attrs:
                icon = Gio.Icon.deserialize(attrs['icon'])
                if isinstance(icon, Gio.ThemedIcon):
                    item['icon'] = next(iter(icon.get_names()), '')
            if group:
                state = group.get_action_state(name)
                if state is not None:
                    if target is not None:
                        item.update(toggle='radio', checked=state.equal(target))
                    elif state.is_of_type(GLib.VariantType.new('b')):
                        item.update(toggle='checkmark', checked=state.get_boolean())
            if submenu is not None:
                item['submenu'] = True
                item['children'] = self.read(submenu, key, ancestors | {model}, depth + 1)
                submenu_action = value('submenu-action')
                if submenu_action:
                    self.actions[item['id']] = (submenu_action, None, True)
            elif group:
                self.actions[item['id']] = (action, target, False)
            else:
                item['enabled'] = False
            result.append(item)
        while result and result[-1]['separator']:
            result.pop()
        return result

    def request(self, action, ident):
        record = self.actions.get(ident)
        if not record or self.closed:
            return
        detailed, target, submenu = record
        group, name = self.resolve(detailed)
        if not group or not group.get_action_enabled(name):
            return
        if submenu and action in ('open', 'close'):
            state = group.get_action_state(name)
            if state is not None and state.is_of_type(GLib.VariantType.new('b')):
                group.change_action_state(name, GLib.Variant('b', action == 'open'))
        elif action == 'trigger' and not submenu:
            parameter = group.get_action_parameter_type(name)
            if (parameter is None and target is None or
                    parameter is not None and target is not None and target.is_of_type(parameter)):
                group.activate_action(name, target)
