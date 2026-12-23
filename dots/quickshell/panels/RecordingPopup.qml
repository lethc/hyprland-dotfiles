pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../core"
import "../services/AudioMixerLogic.js" as Mixer
import "../widgets"

// Who is recording audio: opened from the bar's recording control, and gone with it.
AnimatedPopup {
    id: popup
    required property var barWindow
    // Shared AudioCaptureState.
    required property var capture
    // Shared DesktopState, for the icons.
    required property var desktop
    property real positionX: 0
    readonly property bool recording: !!capture?.recording

    function iconFor(desktopId, iconName, appName) {
        const name = appName.toLowerCase();
        const entry = [desktopId, desktopId.replace(/-bin$/, ""), name, name.replace(/ /g, "-")].map(id => id ? DesktopEntries.heuristicLookup(id) : null).find(found => found);
        return desktop.appIcon(entry?.icon || iconName || "audio-input-microphone");
    }

    anchor.rect.x: Math.max(8, Math.min(positionX, barWindow.width - implicitWidth - 8))
    anchor.rect.y: DesktopStyle.popupY(barWindow.height, implicitHeight, 8)
    anchor.window: barWindow
    color: "transparent"
    implicitHeight: Math.min(92 + list.implicitHeight, barWindow.screen.height - 140)
    implicitWidth: Math.min(340, barWindow.screen.width - 24)
    onRecordingChanged: if (!recording) visible = false

    // The rows stay the same objects while the streams behind them change.
    readonly property var entries: capture?.recorders ?? []
    onEntriesChanged: if (entries.length) Mixer.reconcile(apps, entries)
    ListModel { id: apps }

    GlassSurface {
        BarReveal { shown: popup.visible }
        anchors.fill: parent
        border.width: 0
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 20)
        focus: true
        Keys.onEscapePressed: popup.visible = false
        Text {
            x: 20; y: 17; width: parent.width - 76
            text: Language.tr("Grabando audio", "Recording audio")
            color: Theme.text
            font.family: Appearance.uiFont; font.pixelSize: 18; font.bold: true
            elide: Text.ElideRight
        }
        ChoiceChip {
            x: parent.width - 48; y: 13; width: 28; text: "×"
            onClicked: popup.visible = false
        }
        Text {
            x: 20; y: 46; width: parent.width - 40
            text: apps.count === 1 ? Language.tr("Una aplicación está escuchando", "One application is listening")
                : Language.tr(apps.count + " aplicaciones están escuchando", apps.count + " applications are listening")
            color: Theme.muted
            font.family: Appearance.uiFont; font.pixelSize: 12
            elide: Text.ElideRight
        }
        Flickable {
            id: scrollArea
            x: 16; y: 76; width: parent.width - 32; height: parent.height - y - 16
            clip: true
            contentHeight: list.implicitHeight
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: list
                width: scrollArea.width
                spacing: 8
                Repeater {
                    model: apps
                    Rectangle {
                        id: row
                        required property string appName
                        required property string iconName
                        required property string desktopId
                        required property string process
                        required property string pid
                        required property bool microphone
                        required property bool system
                        required property string devices
                        required property string pages
                        readonly property string title: (appName || Language.t("Aplicación")) + (pages ? " · " + pages : "")
                        readonly property string heard: microphone && system ? Language.tr("Micrófono y sonido del equipo", "Microphone and computer sound")
                            : system ? Language.tr("Sonido del equipo", "Computer sound") : Language.tr("Micrófono", "Microphone")
                        width: list.width
                        height: 72
                        radius: DesktopStyle.i3 ? 0 : 10
                        color: Appearance.control
                        Accessible.name: title + ". " + heard
                        AppIcon {
                            x: 12; width: 32; height: 32
                            anchors.verticalCenter: parent.verticalCenter
                            iconSource: popup.iconFor(row.desktopId, row.iconName, row.appName)
                        }
                        Column {
                            x: 56; width: parent.width - 68
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2
                            Text {
                                width: parent.width
                                text: row.title
                                textFormat: Text.PlainText; elide: Text.ElideRight
                                color: Theme.text
                                font.family: Appearance.uiFont; font.pixelSize: 13; font.bold: true
                            }
                            Text {
                                width: parent.width
                                text: row.heard + (row.devices ? " · " + row.devices : "")
                                textFormat: Text.PlainText; elide: Text.ElideRight
                                color: Theme.accent
                                font.family: Appearance.uiFont; font.pixelSize: 11
                            }
                            Text {
                                width: parent.width
                                visible: text !== ""
                                text: row.process ? Language.tr("Proceso ", "Process ") + row.process + (row.pid ? " · PID " + row.pid : "") : ""
                                textFormat: Text.PlainText; elide: Text.ElideRight
                                color: Theme.muted
                                font.family: Appearance.uiFont; font.pixelSize: 11
                            }
                        }
                    }
                }
            }
        }
    }
}
