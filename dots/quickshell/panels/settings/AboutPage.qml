pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import "../../core"
import "../../widgets"

SettingsPage {
    id: page
    property var info: ({})
    function uptime(seconds) {
        const h = Math.floor(seconds / 3600), m = Math.floor(seconds % 3600 / 60);
        return h > 0 ? h + " h " + m + " min" : m + " min";
    }
    Process {
        running: true
        command: ["python3", Quickshell.shellPath("scripts/system_about.py")]
        stdout: StdioCollector {
            onStreamFinished: {
                try { page.info = JSON.parse(this.text); } catch (e) {}
            }
        }
    }
    Rectangle {
        width: parent.width
        height: 120
        radius: DesktopStyle.i3 ? 0 : 10
        color: Theme.alpha(Theme.surface, Appearance.light ? .9 : .7)
        ArchLogo {
            id: logo
            x: 24
            anchors.verticalCenter: parent.verticalCenter
            width: 64
            height: 64
        }
        Column {
            x: logo.x + logo.width + 20
            anchors.verticalCenter: parent.verticalCenter
            spacing: 4
            Text {
                text: page.info.os || "Linux"
                color: Theme.text
                font.family: Appearance.uiFont
                font.pixelSize: 22
                font.bold: true
            }
            Text {
                text: "Hyprland " + (page.info.hyprland || "") + " · Quickshell " + ((page.info.quickshell || "").replace(/^Quickshell\s*/, "").split(" ")[0])
                color: Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 12
            }
        }
    }
    SettingsGroup {
        title: Language.tr("Equipo", "Computer")
        Repeater {
            model: [
                [Language.tr("Nombre del equipo", "Computer name"), page.info.hostname],
                [Language.tr("Usuario", "User"), page.info.user],
                [Language.tr("Núcleo", "Kernel"), page.info.kernel ? page.info.kernel + " · " + page.info.architecture : ""],
                [Language.tr("Procesador", "Processor"), page.info.cpu ? page.info.cpu + " · " + page.info.cores + Language.tr(" hilos", " threads") : ""],
                [Language.tr("Gráficos", "Graphics"), page.info.gpu],
                [Language.tr("Memoria", "Memory"), page.info.memory ? page.info.memory[Language.english ? 1 : 0] : ""],
                [Language.tr("Sesión", "Session"), page.info.session ? page.info.session.replace("wayland", "Wayland") : ""],
                [Language.tr("Tiempo encendido", "Uptime"), page.info.uptime !== undefined ? page.uptime(page.info.uptime) : ""],
                [Language.tr("Zona horaria", "Time zone"), (page.info.timezone || "").replace(/_/g, " "), Language.tr("Se cambia con timedatectl set-timezone", "Change it with timedatectl set-timezone")]
            ]
            SettingsRow {
                id: fact
                required property var modelData
                title: modelData[0]
                detail: modelData[2] || ""
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, fact.width * .6)
                    horizontalAlignment: Text.AlignRight
                    elide: Text.ElideRight
                    text: fact.modelData[1] || "—"
                    color: Theme.muted
                    font.family: Appearance.uiFont
                    font.pixelSize: 12
                }
            }
        }
    }
}
