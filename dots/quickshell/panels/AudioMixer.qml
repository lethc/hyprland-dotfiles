pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Services.Pipewire
import "../core"
import "../widgets"
import "../services/AudioMixerLogic.js" as Logic

Column {
    id: mixer
    property bool active: false
    readonly property var streams: Pipewire.nodes.values.filter(node => Logic.isPlayback(node))
    readonly property var appGroups: active ? Logic.groups(streams) : []
    spacing: 5
    function streamsFor(id) {
        return active ? streams.filter(node => node?.ready && Logic.appId(node) === id) : [];
    }
    function iconFor(desktopId, iconName, name) {
        const entry = DesktopEntries.heuristicLookup(desktopId)
            || DesktopEntries.heuristicLookup(desktopId.replace(/-bin$/, ""))
            || DesktopEntries.heuristicLookup(name.toLowerCase());
        return Quickshell.iconPath(iconName || entry?.icon || "audio-x-generic");
    }
    PwObjectTracker { objects: mixer.active ? mixer.streams : [] }
    ListModel { id: apps }
    onAppGroupsChanged: Logic.reconcile(apps, appGroups)
    Text {
        text: Language.t("Volumen por aplicación")
        font.family: "Google Sans Flex"; font.pixelSize: 12; font.bold: true
        color: Theme.text
        topPadding: 6
    }
    Text {
        width: parent.width
        visible: apps.count === 0
        text: !Pipewire.ready || (mixer.active && mixer.streams.some(node => !node?.ready))
            ? Language.t("Conectando al audio…") : Language.t("No hay aplicaciones con audio en esta sesión")
        color: Theme.muted; wrapMode: Text.Wrap
        font.family: "Google Sans Flex"; font.pixelSize: 12
        bottomPadding: 8
    }
    Repeater {
        model: apps
        Column {
            id: appRow
            required property string appId
            required property string appName
            required property string iconName
            required property string desktopId
            readonly property var nodes: mixer.streamsFor(appId)
            readonly property bool browser: Logic.isBrowser(nodes)
            property bool expanded: false
            readonly property var entries: expanded && browser ? Logic.streamEntries(nodes) : []
            width: mixer.width
            spacing: 4
            ListModel { id: streamModel }
            onEntriesChanged: Logic.reconcile(streamModel, entries)
            AudioMixerControl {
                width: parent.width
                caption: appRow.appName || Language.t("Aplicación")
                iconSource: mixer.iconFor(appRow.desktopId, appRow.iconName, appRow.appName)
                nodes: appRow.nodes
                expandable: appRow.browser
                expanded: appRow.expanded
                onExpansionRequested: appRow.expanded = !appRow.expanded
            }
            Repeater {
                model: streamModel
                AudioMixerControl {
                    required property string appId
                    required property string appName
                    required property int index
                    x: 12
                    width: appRow.width - 12
                    caption: appName || Language.t("Audio") + " " + (index + 1)
                    iconSource: ""
                    streamControl: true
                    nodes: Logic.nodesForStream(appRow.nodes, appId)
                }
            }
        }
    }
}
