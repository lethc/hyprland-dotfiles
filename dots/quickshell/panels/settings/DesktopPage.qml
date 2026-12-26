pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"
import "../../services/Countdowns.js" as Countdowns
import "../../services/DesktopWidgets.js" as Widgets

SettingsPage {
    id: page
    property var desktopFiles: null
    readonly property bool ready: !!desktopFiles && desktopFiles.preferencesReady
    signal countdownOptionsRequested()
    SettingsGroup {
        title: Language.tr("Escritorio", "Desktop")
        SettingsRow {
            objectName: "desktop-page"
            title: Language.tr("Widget de escritorio", "Desktop widget")
            detail: Language.tr("Iconos de la carpeta Escritorio y menú contextual sobre el fondo de pantalla", "Desktop folder icons and the right-click menu over the wallpaper")
            DesktopSwitch {
                objectName: "desktop-enabled-switch"
                anchors.verticalCenter: parent.verticalCenter
                enabled: page.ready
                checked: !page.desktopFiles || page.desktopFiles.enabled
                onToggled: if (page.desktopFiles) page.desktopFiles.setEnabled(checked)
                Accessible.name: Language.tr("Widget de escritorio", "Desktop widget")
            }
        }
    }
    SettingsGroup {
        objectName: "desktop-widgets"
        visible: page.ready && page.desktopFiles.enabled
        title: Language.tr("Widgets de TickTick", "TickTick widgets")
        detail: Language.tr("Los que están en el mismo lado se apilan solos; arrástralos para cambiar el orden o llevarlos a otro sitio", "The ones on the same side stack up by themselves; drag them to change the order or take them elsewhere")
        Repeater {
            model: page.ready ? Widgets.IDS : []
            SettingsRow {
                id: entry
                required property string modelData
                readonly property bool shown: page.desktopFiles.widgetEnabled(modelData)
                divider: modelData !== Widgets.IDS[0]
                title: Widgets.title(modelData, Language)
                detail: shown && page.desktopFiles.widgetMessages[modelData] || {
                    countdowns: Language.tr("Los días que faltan para cada fecha", "The days left until each date"),
                    today: Language.tr("Las tareas de hoy y las atrasadas, para completarlas o añadir otra", "Today's and overdue tasks, to complete them or add another"),
                    habits: Language.tr("El progreso y la racha de cada hábito, para marcarlo", "The progress and streak of each habit, to check it in")
                }[modelData]
                DesktopButton {
                    objectName: "widget-options-" + entry.modelData
                    visible: entry.modelData === "countdowns" && entry.shown
                    anchors.verticalCenter: parent.verticalCenter
                    text: Language.tr("Opciones", "Options")
                    Accessible.name: Language.tr("Opciones de las cuentas regresivas", "Countdown options")
                    onClicked: page.countdownOptionsRequested()
                }
                DesktopSwitch {
                    objectName: "widget-switch-" + entry.modelData
                    anchors.verticalCenter: parent.verticalCenter
                    checked: entry.shown
                    onToggled: {
                        page.desktopFiles.setWidgetEnabled(entry.modelData, checked);
                        checked = Qt.binding(() => entry.shown);
                    }
                    Accessible.name: entry.title
                }
            }
        }
        SettingsRow {
            title: Language.tr("Tamaño de los widgets", "Widget size")
            SettingsCombo {
                objectName: "widget-size"
                options: Countdowns.choices(Object.keys(Countdowns.SIZES), Countdowns.sizeLabel, Language)
                value: page.desktopFiles?.widgetSize ?? "normal"
                onPicked: v => page.desktopFiles.setWidgetSize(v)
            }
        }
    }
    SettingsGroup {
        objectName: "desktop-monitors"
        visible: page.ready && page.desktopFiles.enabled && page.desktopFiles.monitorNames.length > 1
        title: Language.tr("Monitores", "Monitors")
        detail: Language.tr("Cada monitor recuerda dónde colocas en él los iconos y los widgets", "Each monitor remembers where you place the icons and widgets on it")
        WidgetMonitorRow {
            desktopFiles: page.desktopFiles
            title: Language.tr("Mostrar los widgets en", "Show the widgets on")
            detail: Language.tr("Vale para todos los que no tengan un monitor propio", "Applies to all that have no monitor of their own")
        }
        WidgetMonitorRow {
            desktopFiles: page.desktopFiles
            widget: "icons"
            title: Language.tr("Iconos del escritorio", "Desktop icons")
        }
        Repeater {
            model: page.ready ? Widgets.IDS : []
            WidgetMonitorRow {
                required property string modelData
                divider: true
                desktopFiles: page.desktopFiles
                widget: modelData
                title: Widgets.title(modelData, Language)
                detail: page.desktopFiles.widgetEnabled(modelData) ? "" : Language.tr("Ahora está oculto", "Hidden at the moment")
            }
        }
    }
    SettingsGroup {
        visible: page.ready && page.desktopFiles.enabled
        title: Language.tr("Iconos", "Icons")
        SettingsRow {
            title: Language.tr("Tamaño de los iconos", "Icon size")
            SettingsCombo {
                options: [Language.tr("Muy pequeño", "Tiny"), Language.tr("Pequeño", "Small"), Language.tr("Mediano", "Medium"), Language.tr("Grande", "Large"), Language.tr("Muy grande", "Huge")].map((label, value) => ({value, label}))
                value: page.desktopFiles?.iconSizeIndex ?? 1
                onPicked: v => page.desktopFiles.setIconSize(v)
            }
        }
        SettingsRow {
            objectName: "desktop-label-style"
            title: Language.tr("Nombres de los iconos", "Icon names")
            detail: Language.tr("Cómo se leen sobre el fondo de pantalla", "How they read over the wallpaper")
            SettingsCombo {
                options: [
                    {value: "pill", label: Language.tr("Con píldora", "With plate")},
                    {value: "macos", label: Language.tr("Con contorno", "With outline")},
                    {value: "classic", label: Language.tr("Clásico (sombra suave)", "Classic (soft shadow)")}
                ]
                value: page.desktopFiles?.labelStyle ?? "pill"
                onPicked: v => page.desktopFiles.setLabelStyle(v)
            }
        }
        SettingsRow {
            title: Language.tr("Ordenar por", "Sort by")
            SettingsCombo {
                options: [
                    {value: "name", label: Language.tr("Nombre", "Name")},
                    {value: "mtime", label: Language.tr("Fecha de modificación", "Date modified")},
                    {value: "ctime", label: Language.tr("Fecha de creación", "Date created")},
                    {value: "size", label: Language.tr("Tamaño", "Size")},
                    {value: "type", label: Language.tr("Tipo", "Type")}
                ]
                value: page.desktopFiles?.sort ?? "name"
                onPicked: v => page.desktopFiles.setSort(v)
            }
        }
        SettingsRow {
            title: Language.tr("Organizar automáticamente", "Auto-arrange")
            DesktopSwitch {
                anchors.verticalCenter: parent.verticalCenter
                checked: !!page.desktopFiles?.autoArrange
                onToggled: page.desktopFiles.setAutoArrange(checked)
            }
        }
    }
    SettingsGroup {
        visible: page.ready && page.desktopFiles.enabled
        title: Language.tr("Colecciones", "Collections")
        SettingsRow {
            objectName: "desktop-group"
            title: Language.tr("Agrupar por tipo", "Group by type")
            detail: Language.tr("Reúne los archivos en colecciones a la derecha del escritorio", "Gathers files into collections on the right of the desktop")
            DesktopSwitch {
                objectName: "desktop-group-switch"
                anchors.verticalCenter: parent.verticalCenter
                checked: !!page.desktopFiles?.organized
                onToggled: checked ? page.desktopFiles.organize() : page.desktopFiles.ungroup()
                Accessible.name: Language.tr("Agrupar por tipo", "Group by type")
            }
        }
        DesktopCategories {
            objectName: "desktop-categories"
            visible: !!page.desktopFiles?.organized
            desktopFiles: page.desktopFiles
        }
        SettingsRow {
            objectName: "desktop-hide-shortcut"
            visible: !!page.desktopFiles?.organized
            title: Language.tr("Poder ocultarlas con Alt+O", "Allow hiding them with Alt+O")
            detail: Language.tr("También desde el clic derecho del escritorio", "Also from the desktop's right-click menu")
            DesktopSwitch {
                objectName: "desktop-hide-shortcut-switch"
                anchors.verticalCenter: parent.verticalCenter
                checked: page.desktopFiles?.hideShortcut ?? true
                onToggled: page.desktopFiles.setHideShortcut(checked)
                Accessible.name: Language.tr("Poder ocultarlas con Alt+O", "Allow hiding them with Alt+O")
            }
        }
    }
    Text {
        objectName: "desktop-error"
        visible: text !== ""
        width: parent.width
        wrapMode: Text.Wrap
        text: page.desktopFiles?.error ?? ""
        color: Theme.red
        font.family: Appearance.uiFont
        font.pixelSize: 11
    }
}
