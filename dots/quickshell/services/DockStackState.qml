pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import QtQuick
import Qt.labs.folderlistmodel
import "../core"

// The folder shown by the dock stack, shared by every monitor. It reloads when
// entries appear or disappear and each time a stack opens.
Scope {
    id: stack

    readonly property var folders: [
        {id: "downloads", name: Language.t("Descargas"), icon: "folder-downloads"},
        {id: "home", name: Language.t("Carpeta personal"), icon: "user-home"},
        {id: "desktop", name: Language.t("Escritorio"), icon: "user-desktop"},
        {id: "documents", name: Language.t("Documentos"), icon: "folder-documents"},
        {id: "pictures", name: Language.t("Imágenes"), icon: "folder-pictures"},
        {id: "music", name: Language.t("Música"), icon: "folder-music"},
        {id: "videos", name: Language.t("Vídeos"), icon: "folder-videos"},
        {id: "templates", name: Language.tr("Plantillas", "Templates"), icon: "folder-templates"},
        {id: "public", name: Language.t("Público"), icon: "folder-publicshare"}
    ]
    readonly property var current: folders.find(value => value.id === DockConfig.stackFolder) || folders[0]
    // Offered in the menu: the folders that exist on this account.
    property var available: ["downloads", "home"]
    readonly property var choices: folders.filter(value => available.includes(value.id))
    readonly property string request: DockConfig.stackFolder + "/" + DockConfig.stackSort
    property var items: []
    property int total: 0
    property string error: ""
    property url directoryUrl: ""
    // Which folder/order `items` belongs to, and whether another listing is due.
    property string loaded: ""
    property bool pending: false
    readonly property bool loading: loaded !== request && !error

    signal toggleRequested

    function refresh() {
        if (lister.running) {
            pending = true;
            return;
        }
        pending = false;
        lister.command = ["python3", Paths.script("dock-stack.py"), "list", DockConfig.stackFolder, DockConfig.stackSort];
        lister.running = true;
    }
    function open(name) {
        Language.execDetached({command: ["python3", Paths.script("dock-stack.py"), "open", DockConfig.stackFolder, name], environment: Language.environment});
    }
    function accept(line) {
        let message;
        try {
            message = JSON.parse(line);
        } catch (e) {
            return;
        }
        if (message.type === "error") {
            error = message.message;
            items = [];
            total = 0;
        } else if (message.type === "items" && message.folder + "/" + message.sort === request) {
            error = "";
            items = message.items;
            total = message.total;
            available = message.folders;
            directoryUrl = message.directoryUri;
            loaded = request;
        } else if (message.type === "thumb" && loaded.startsWith(message.folder + "/")) {
            items = items.map(item => item.name === message.name ? Object.assign({}, item, {thumb: message.thumb}) : item);
        }
    }

    onRequestChanged: {
        error = "";
        // Never show one folder's files under another folder's name.
        if (!loaded.startsWith(DockConfig.stackFolder + "/")) {
            items = [];
            total = 0;
            directoryUrl = "";
        }
        refresh();
    }
    Component.onCompleted: refresh()

    Process {
        id: lister

        stdout: SplitParser {
            onRead: line => stack.accept(line)
        }
        onExited: (code, status) => {
            if ((code !== 0 || status !== 0) && !stack.error)
                stack.error = Language.tr("No se pudo leer la carpeta.", "Could not read the folder.");
            if (stack.pending)
                Qt.callLater(stack.refresh);
        }
    }
    FolderListModel {
        id: watcher

        // Only a change notifier; `settle` ignores it until a folder is listed.
        folder: stack.directoryUrl
        showDirs: true
        showHidden: false
    }
    Connections {
        function onRowsInserted() {
            settle.restart();
        }
        function onRowsRemoved() {
            settle.restart();
        }
        function onModelReset() {
            settle.restart();
        }

        target: watcher
    }
    Timer {
        id: settle

        interval: 400
        onTriggered: if (stack.directoryUrl.toString())
            stack.refresh()
    }
    IpcHandler {
        function status(): string {
            return JSON.stringify({
                folder: DockConfig.stackFolder,
                sort: DockConfig.stackSort,
                display: DockConfig.stackDisplay,
                view: DockConfig.stackView,
                total: stack.total,
                listed: stack.items.length,
                error: stack.error
            });
        }
        function toggle(): void {
            stack.toggleRequested();
        }

        target: "stack"
    }
}
