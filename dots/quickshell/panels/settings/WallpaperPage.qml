pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import QtQuick
import "../../core"
import "../../widgets"

// The folder the wallpaper picker (Ctrl + P) and Super + Z choose from.
SettingsPage {
    id: page
    // Last answer of scripts/wallpaper-picker.py.
    property var info: ({})
    function run(args) {
        if (helper.running)
            return;
        helper.command = ["python3", Quickshell.shellPath("scripts/wallpaper-picker.py")].concat(args);
        helper.running = true;
    }
    Process {
        id: helper
        objectName: "wallpaper-helper"
        running: true
        command: ["python3", Quickshell.shellPath("scripts/wallpaper-picker.py"), "folder"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { page.info = JSON.parse(this.text); } catch (e) {}
            }
        }
    }
    SettingsGroup {
        title: Language.tr("Carpeta de fondos", "Wallpaper folder")
        detail: Language.tr("El selector y Super + Z eligen entre las imágenes de esta carpeta y sus subcarpetas. Las que están dentro de una carpeta «light» o «dark» cuentan como claras u oscuras; el resto solo aparece en Todos.", "The picker and Super + Z choose from the images in this folder and its subfolders. Those inside a “light” or “dark” folder count as light or dark; the rest only show under All.")
        SettingsRow {
            objectName: "wallpaper-folder"
            title: Language.tr("Carpeta", "Folder")
            detail: page.info.root || ""
            DesktopButton {
                objectName: "wallpaper-folder-choose"
                primary: true
                enabled: !helper.running
                text: Language.tr("Elegir carpeta…", "Choose folder…")
                onClicked: page.run(["choose-folder", Language.tr("Elegir carpeta de fondos", "Choose the wallpaper folder")])
            }
            DesktopButton {
                objectName: "wallpaper-folder-reset"
                visible: page.info.custom === true
                enabled: !helper.running
                text: Language.tr("Restablecer", "Reset")
                onClicked: page.run(["reset-folder"])
            }
        }
        SettingsRow {
            objectName: "wallpaper-folder-count"
            visible: page.info.exists === true
            title: page.info.count === 1 ? Language.tr("1 imagen", "1 image") : Language.tr("%1 imágenes", "%1 images").arg(page.info.count)
            detail: Language.tr("%1 claras · %2 oscuras · %3 sin clasificar", "%1 light · %2 dark · %3 unsorted").arg(page.info.light).arg(page.info.dark).arg(page.info.count - page.info.light - page.info.dark)
        }
    }
    Text {
        objectName: "wallpaper-folder-error"
        visible: page.info.exists === false || !!page.info.error
        width: parent.width
        wrapMode: Text.WordWrap
        text: page.info.error === "zenity" ? Language.tr("Falta zenity para abrir el selector de carpetas.", "zenity is needed to open the folder chooser.")
            : page.info.error === "missing" ? Language.tr("Esa carpeta no existe.", "That folder does not exist.")
            : Language.tr("La carpeta elegida ya no existe; el selector no tiene fondos que mostrar.", "The chosen folder no longer exists; the picker has no wallpapers to show.")
        color: Theme.red
        font.family: Appearance.uiFont
        font.pixelSize: 12
    }
}
