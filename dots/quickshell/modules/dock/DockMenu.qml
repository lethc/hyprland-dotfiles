pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../../core"
import "../../widgets"

PopupWindow {
    id: menu

    required property var dockWindow
    property var entry: null
    readonly property var rows: buildRows()
    property var sourceItem: null
    property point sourcePoint: Qt.point(0, 0)
    required property var state

    function buildRows() {
        if (!entry)
            return [];
        const result = [];
        if (entry.kind === "launchpad") {
            result.push({name: Language.tr("Mostrar aplicaciones", "Show applications"), icon: "apps",
                         run: () => dockWindow.activate(entry, 0, sourceItem)});
        } else if (entry.kind === "app") {
            const id = entry.appId;
            const matches = state.windowsFor(id);
            if (state.findEntry(id)) {
                result.push({
                    name: Language.t("Abrir nueva ventana"),
                    icon: "add",
                    run: () => state.launch(id)
                });
                result.push({
                    name: state.pins.includes(id) ? Language.t("Quitar del dock") : Language.t("Fijar en el dock"),
                    icon: "keep",
                    run: () => state.pins.includes(id) ? state.unpin(id) : state.pin(id)
                });
            }
            result.push({
                name: state.isRecentExcluded(id) ? Language.t("Mostrar en recientes") : Language.t("Excluir de recientes"),
                icon: state.isRecentExcluded(id) ? "visibility" : "visibility_off",
                run: () => state.toggleRecentExclusion(id)
            });
            for (const w of matches) {
                result.push({
                    name: w.title || entry.name,
                    icon: state.isMinimized(w) ? "open_in_new" : "web_asset",
                    run: () => state.activate(w)
                });
                if (!state.isMinimized(w))
                    result.push({
                        name: Language.t("Minimizar · ") + (w.title || entry.name),
                        icon: "remove",
                        run: () => state.minimize(w)
                    });
            }
            // Closing actions stay last and target individual windows, including
            // minimized ones. Keep DockState's address/PID guarded close path.
            for (const w of matches)
                result.push({
                    name: matches.length === 1 ? Language.t("Cerrar ventana") : Language.t("Cerrar · ") + (w.title || entry.name),
                    icon: "close",
                    destructive: true,
                    run: () => state.closeWindow(w)
                });
        } else if (entry.kind === "minimized") {
            const w = state.windows.find(value => state.windowAddress(value) === entry.address);
            if (w) {
                result.push({
                    name: "Restaurar ventana",
                    icon: "open_in_new",
                    run: () => state.restore(w)
                });
                result.push({
                    name: Language.t("Cerrar ventana"),
                    icon: "close",
                    destructive: true,
                    run: () => state.closeWindow(w)
                });
            }
        } else if (entry.kind === "more") {
            for (const item of state.minimizedItems) {
                result.push({
                    name: item.name,
                    icon: "open_in_new",
                    run: () => state.restoreAddress(item.address)
                });
            }
        } else if (entry.kind === "downloads") {
            const folders = [
                { kind: "downloads", name: Language.t("Abrir Descargas"), icon: "download" },
                { kind: "home", name: Language.t("Carpeta personal"), icon: "home" },
                { kind: "desktop", name: Language.t("Escritorio"), icon: "desktop_windows" },
                { kind: "documents", name: Language.t("Documentos"), icon: "description" },
                { kind: "pictures", name: Language.t("Imágenes"), icon: "image" },
                { kind: "music", name: Language.t("Música"), icon: "music_note" },
                { kind: "videos", name: Language.t("Vídeos"), icon: "movie" },
                { kind: "templates", name: "Plantillas", icon: "file_copy" },
                { kind: "public", name: Language.t("Público"), icon: "folder_shared" }
            ];
            for (const folder of folders)
                result.push({
                    name: folder.name,
                    icon: folder.icon,
                    run: () => state.openFolder(folder.kind)
                });
        } else {
            result.push({
                name: Language.t("Abrir Papelera"),
                icon: "folder_open",
                run: () => state.openFolder(entry.kind)
            });
        }
        return result;
    }
    function open(value, item) {
        entry = value;
        sourceItem = item;
        sourcePoint = item.mapToItem(dockWindow.contentItem, item.width / 2, item.height / 2);
        visible = true;
    }

    anchor.rect.x: dockWindow.horizontal ? Math.max(8, Math.min(sourcePoint.x - implicitWidth / 2, dockWindow.width - implicitWidth - 8)) : DockConfig.position === "left" ? dockWindow.bodyX + dockWindow.bodyWidth + 8 : dockWindow.bodyX - implicitWidth - 8
    anchor.rect.y: dockWindow.horizontal ? dockWindow.bodyY - implicitHeight - 8 : Math.max(8, Math.min(sourcePoint.y - implicitHeight / 2, dockWindow.height - implicitHeight - 8))
    anchor.window: dockWindow
    color: "transparent"
    grabFocus: true
    implicitHeight: Math.min(480, 42 + rows.length * 24 + (state.error || DockConfig.error ? 45 : 0))
    implicitWidth: 252
    visible: false

    MenuSurface {
        anchors.fill: parent
        border.color: Appearance.hairline
        color: Appearance.panel
        legacyRadius: 12

        Text {
            color: Theme.muted
            elide: Text.ElideRight
            font.family: Appearance.uiFont
            font.pixelSize: 12
            text: menu.entry?.name || "Dock"
            textFormat: Text.PlainText
            width: parent.width - 24
            x: 12
            y: 10
        }
        ListView {
            clip: true
            height: parent.height - 40 - (menu.state.error || DockConfig.error ? 45 : 0)
            model: menu.rows
            width: parent.width - 12
            x: 6
            y: 34

            delegate: Rectangle {
                id: row

                required property var modelData

                color: Appearance.menuFill(mouse.containsMouse, mouse.containsMouse ? Appearance.hover : "transparent")
                height: 24
                radius: DesktopStyle.i3 ? 0 : 4
                width: ListView.view.width

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    color: Appearance.menuInk(mouse.containsMouse, row.modelData.destructive ? Theme.red : Theme.muted)
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 15
                    text: row.modelData.icon
                    x: 8
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    color: Appearance.menuInk(mouse.containsMouse, row.modelData.destructive ? Theme.red : Theme.text)
                    elide: Text.ElideRight
                    font.family: Appearance.uiFont
                    font.pixelSize: 12
                    text: row.modelData.name
                    textFormat: Text.PlainText
                    width: parent.width - 44
                    x: 36
                }
                MouseArea {
                    id: mouse

                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    hoverEnabled: true

                    onClicked: {
                        menu.visible = false;
                        row.modelData.run();
                    }
                }
            }
        }
        Text {
            anchors.bottom: parent.bottom
            anchors.left: parent.left
            anchors.margins: 8
            anchors.right: parent.right
            color: Theme.red
            elide: Text.ElideRight
            font.family: Appearance.uiFont
            font.pixelSize: 11
            maximumLineCount: 2
            text: menu.state.error || DockConfig.error
            visible: !!(menu.state.error || DockConfig.error)
            wrapMode: Text.Wrap
        }
    }
}
