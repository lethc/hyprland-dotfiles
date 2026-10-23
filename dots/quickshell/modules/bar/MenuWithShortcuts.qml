pragma ComponentBehavior: Bound
import QtQuick
import "../../core"

// Decorate a local snapshot; application menus and their D-Bus IDs stay intact.
QtObject {
    id: provider
    required property var source
    readonly property bool available: source.available
    readonly property string address: source.address
    readonly property int token: source.token
    readonly property var decoration: {
        const used = new Set();
        function collect(items) {
            for (const item of items) {
                used.add(item.id);
                collect(item.children || []);
            }
        }
        collect(source.items);
        let nextId = 2147483640;
        function allocate() {
            while (used.has(nextId))
                --nextId;
            used.add(nextId);
            return nextId--;
        }
        const guideId = allocate();
        const helpId = allocate();
        const separatorId = allocate();
        const guide = {
            id: guideId,
            label: Language.t("Atajos de Hyprland…"),
            enabled: true,
            submenu: false,
            children: [],
            separator: false,
            shortcut: "Super+F1"
        };
        let found = false;
        const items = source.items.map(item => {
            const label = item.label.replace(/[&_]/g, "").toLocaleLowerCase();
            if (found || !["ayuda", "help", "hilfe", "aide"].includes(label))
                return item;
            found = true;
            return Object.assign({}, item, {
                submenu: true,
                children: (item.children || []).concat([
                    {
                        id: separatorId,
                        separator: true,
                        enabled: false,
                        children: []
                    },
                    guide])
            });
        });
        if (!found && items.length)
            items.push({
                id: helpId,
                label: "Ayuda",
                enabled: true,
                submenu: true,
                children: [guide],
                separator: false
            });
        return {
            items: items,
            guideId: guideId,
            helpId: helpId,
            separatorId: separatorId,
            localHelp: !found
        };
    }
    readonly property var items: decoration.items
    signal shortcutsRequested

    function request(action, id) {
        if (id === decoration.guideId) {
            if (action === "trigger")
                Qt.callLater(() => provider.shortcutsRequested());
        } else if (id !== decoration.separatorId && !(decoration.localHelp && id === decoration.helpId)) {
            source.request(action, id);
        }
    }
}
