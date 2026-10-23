pragma ComponentBehavior: Bound
import Quickshell
import QtCore
import QtQuick
import "../../core"

// A local provider with the same tree/request contract as the D-Bus menu bridge.
// It never replaces a focused application's menu, even if that app exports none.
QtObject {
    id: desktop

    required property bool enabled
    required property string workspaceName
    readonly property bool available: enabled && workspaceName !== ""
    readonly property string address: available ? "desktop:" + workspaceName : ""
    readonly property int token: 0

    signal actionRequested(string action)

    function entry(id, label, action = "", children = [], enabled = true) {
        return {
            id: id,
            label: label,
            action: action,
            children: children,
            submenu: children.length > 0,
            enabled: enabled,
            separator: false,
            checked: false,
            toggle: "",
            icon: "",
            shortcut: ""
        };
    }
    function separator(id) {
        return Object.assign(entry(id, ""), {
            separator: true,
            enabled: false
        });
    }
    function find(entries, id) {
        for (const item of entries) {
            if (item.id === id)
                return item;
            const child = find(item.children, id);
            if (child)
                return child;
        }
        return null;
    }
    function request(action, id) {
        if (!available || action !== "trigger")
            return;
        const item = find(items, id);
        if (!item?.enabled || item.submenu || item.separator)
            return;
        if (item.action.startsWith("folder:")) {
            const locations = {
                home: StandardPaths.HomeLocation,
                desktop: StandardPaths.DesktopLocation,
                documents: StandardPaths.DocumentsLocation,
                downloads: StandardPaths.DownloadLocation,
                pictures: StandardPaths.PicturesLocation,
                music: StandardPaths.MusicLocation,
                movies: StandardPaths.MoviesLocation
            };
            const name = item.action.slice(7);
            const url = name === "trash" ? "trash:/" : String(StandardPaths.writableLocation(locations[name]));
            if (url)
                Language.execDetached(["dolphin", url]);
        } else if (item.action === "clipboard") {
            Language.execDetached(["clipse-gui"]);
        } else if (item.action.startsWith("https://")) {
            Language.execDetached(["xdg-open", item.action]);
        } else {
            // Let GlobalMenuPopup finish dismissing before another panel opens.
            const selected = item.action;
            Qt.callLater(() => {
                if (desktop.available)
                    desktop.actionRequested(selected);
            });
        }
    }

    readonly property var items: [entry(1, Language.t("Escritorio"), "", [entry(101, "Acerca de este equipo", "system"), separator(102), entry(103, Language.t("Ajustes del sistema…"), "settings"), entry(104, Language.t("Apariencia…"), "theme"), separator(105), entry(106, Language.t("Sesión y apagado…"), "power")]), entry(2, "Archivo", "", [entry(201, "Nueva ventana de archivos", "folder:home"), entry(202, Language.t("Buscar aplicaciones…"), "launcher"), separator(203), entry(204, Language.t("Abrir"), "", [], false), entry(205, Language.t("Mover a la papelera"), "", [], false)]), entry(3, "Editar", "", [entry(301, "Deshacer", "", [], false), entry(302, "Rehacer", "", [], false), separator(303), entry(304, "Cortar", "", [], false), entry(305, "Copiar", "", [], false), entry(306, "Pegar", "", [], false), separator(307), entry(308, "Mostrar portapapeles", "clipboard")]), entry(4, Language.t("Ver"), "", [entry(401, "Mostrar Dock", "dock"), entry(402, Language.t("Mostrar ventanas…"), "windows"), separator(403), entry(404, Language.t("Personalizar apariencia…"), "theme")]), entry(5, "Ir", "", [entry(501, Language.t("Carpeta personal"), "folder:home"), entry(502, Language.t("Escritorio"), "folder:desktop"), entry(503, Language.t("Documentos"), "folder:documents"), entry(504, Language.t("Descargas"), "folder:downloads"), entry(505, "Multimedia", "", [entry(511, Language.t("Imágenes"), "folder:pictures"), entry(512, Language.t("Música"), "folder:music"), entry(513, Language.t("Vídeos"), "folder:movies")]), separator(506), entry(507, "Papelera", "folder:trash")]), entry(6, "Ventana", "", [entry(601, Language.t("Minimizar"), "", [], false), entry(602, "Ampliar", "", [], false), separator(603), entry(604, Language.t("Mostrar todas las ventanas…"), "windows")]), entry(7, "Ayuda", "", [entry(704, Language.t("Atajos de Hyprland…"), "shortcuts"), separator(705), entry(701, "Ayuda de Quickshell", "https://quickshell.org/docs/"), entry(702, "Ayuda de Hyprland", "https://wiki.hypr.land/"), entry(703, "Ayuda de Arch Linux", "https://wiki.archlinux.org/")])]
}
