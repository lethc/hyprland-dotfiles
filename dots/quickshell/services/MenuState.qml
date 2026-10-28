pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import "WebSearchLogic.js" as WebSearch

Scope {
    id: menus
    readonly property string directory: Quickshell.env("XDG_RUNTIME_DIR") + "/quickshell-menus/"
    property var request: null
    signal requested(string monitor)

    function open(token) {
        if (!/^[a-f0-9]{32}$/.test(token)) return "Invalid menu ID";
        let reader = null;
        try {
            reader = requestReader.createObject(menus, {path: directory + token + ".request.json"});
            const data = JSON.parse(reader.text());
            if (data.id !== token || !["input", "select", "web"].includes(data.mode) || typeof data.monitor !== "string"
                || typeof data.prompt !== "string" || typeof data.initial !== "string" || !Array.isArray(data.items)
                || !data.items.every(item => typeof item.label === "string" && typeof item.value === "string" && typeof item.icon === "string"
                    && (item.aliases === undefined || (Array.isArray(item.aliases) && item.aliases.every(alias => typeof alias === "string")))))
                throw new Error("Invalid menu request");
            if (data.mode === "web" && (typeof data.engine !== "string" || (data.engine && !data.items.some(item => item.value === data.engine))))
                throw new Error("Invalid initial search engine");
            if (!Quickshell.screens.some(screen => screen.name === data.monitor)) return "Monitor disconnected";
            if (request) finish(request.id, null);
            request = data;
            requested(data.monitor);
            return "ok";
        } catch (error) {
            return "Could not open menu: " + error.message;
        } finally {
            if (reader) reader.destroy();
        }
    }
    function finish(token, value) {
        // A closing/old surface cannot respond to or cancel a newer request.
        if (!request || request.id !== token) return;
        const data = request;
        const accepted = data.mode === "web" ? WebSearch.validResponse(data.items, value) : typeof value === "string" && (data.mode === "input"
            ? value.trim().length > 0 : data.items.some(item => item.value === value));
        const writer = responseWriter.createObject(menus, {path: directory + token + ".result.json"});
        writer.setText(JSON.stringify({id: token, accepted: accepted, value: accepted ? value : null}));
        request = null;
    }
    Component {
        id: requestReader
        FileView { blockLoading: true; printErrors: false }
    }
    Component {
        id: responseWriter
        FileView {
            printErrors: false
            onSaved: destroy()
            onSaveFailed: destroy()
        }
    }
    Connections {
        target: Quickshell
        function onScreensChanged() {
            if (menus.request && !Quickshell.screens.some(screen => screen.name === menus.request.monitor))
                menus.finish(menus.request.id, null);
        }
    }
    IpcHandler {
        target: "menus"
        function open(id: string): string { return menus.open(id); }
        function cancel(id: string): void { menus.finish(id, null); }
        function status(id: string): string { return menus.request?.id === id ? "active" : "closed"; }
    }
}
