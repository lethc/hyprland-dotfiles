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
    signal advancedRequested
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
    readonly property var devices: active ? Pipewire.nodes.values.filter(node =>
        node && !node.isStream && node.audio && (node.type & PwNodeType.Audio)) : []

    ListModel { id: apps }
    // The system volume (default output), the same control as each app's.
    PwObjectTracker { objects: mixer.active && Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : [] }
    AudioMixerControl {
        objectName: "system-volume"
        device: true
        width: mixer.width
        caption: Language.tr("Volumen del sistema", "System volume")
        symbol: muted ? "volume_off" : percentage < 50 ? "volume_down" : "volume_up"
        nodes: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
        muteTooltip: muted ? Language.tr("Activar el sonido", "Unmute") : Language.tr("Silenciar todo", "Mute everything")
    }
    Repeater {
        model: [true, false]
        Rectangle {
            id: deviceRow
            required property bool modelData
            readonly property var current: modelData ? Pipewire.defaultAudioSink : Pipewire.defaultAudioSource
            readonly property var candidates: mixer.devices.filter(node =>
                (node.type & (modelData ? PwNodeType.Sink : PwNodeType.Source)) !== 0)
            readonly property string title: modelData
                ? Language.tr("Salida de audio", "Audio output")
                : Language.tr("Entrada de audio", "Audio input")
            width: mixer.width
            height: 51
            radius: Appearance.controlRadius
            color: Appearance.control

            Text {
                x: 10
                y: 5
                text: deviceRow.title
                color: Theme.text
                font.family: Appearance.uiFont
                font.pixelSize: 12
                font.bold: true
            }
            SettingsCombo {
                x: 2
                y: 19
                width: deviceRow.width - 4
                Accessible.name: deviceRow.title
                options: deviceRow.candidates.map(node => ({
                    value: node.id,
                    label: node.description || node.nickname || node.name
                }))
                enabled: Pipewire.ready && options.length > 0
                value: deviceRow.current?.id
                displayText: currentIndex >= 0 ? options[currentIndex].label
                    : !Pipewire.ready ? Language.tr("Conectando…", "Connecting…")
                    : options.length ? Language.tr("Seleccionar", "Select")
                    : Language.tr("Sin dispositivos", "No devices")
                onPicked: id => {
                    const node = deviceRow.candidates.find(candidate => candidate.id === id);
                    if (!node || node === deviceRow.current)
                        return;
                    if (deviceRow.modelData)
                        Pipewire.preferredDefaultAudioSink = node;
                    else
                        Pipewire.preferredDefaultAudioSource = node;
                }
            }
        }
    }
    SwitchRow {
        objectName: "volume-sound"
        symbol: "music_note"
        label: Language.tr("Sonido al cambiar el volumen", "Sound when the volume changes")
        on: AppearanceSettings.volumeSound
        onFlipped: AppearanceSettings.setVolumeSound(!AppearanceSettings.volumeSound)
    }
    DesktopButton {
        anchors.right: parent.right
        flat: true
        text: Language.tr("Ajustes avanzados de audio…", "Advanced audio settings…")
        onClicked: mixer.advancedRequested()
    }
    onAppGroupsChanged: Logic.reconcile(apps, appGroups)
    Text {
        text: Language.t("Volumen por aplicación")
        font.family: Appearance.uiFont; font.pixelSize: 12; font.bold: true
        color: Theme.text
        topPadding: 6
    }
    Text {
        width: parent.width
        visible: apps.count === 0
        text: !Pipewire.ready || (mixer.active && mixer.streams.some(node => !node?.ready))
            ? Language.t("Conectando al audio…") : Language.t("No hay aplicaciones con audio en esta sesión")
        color: Theme.muted; wrapMode: Text.Wrap
        font.family: Appearance.uiFont; font.pixelSize: 12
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
