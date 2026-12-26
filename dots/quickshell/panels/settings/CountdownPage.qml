pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"
import "../../services/Countdowns.js" as Countdowns

// The TickTick countdown widget of the desktop.
SettingsPage {
    id: page
    property var desktopFiles: null
    readonly property bool ready: !!desktopFiles && desktopFiles.preferencesReady
    // The widget is drawn by the desktop, so it needs the desktop.
    readonly property bool desktopOff: ready && !desktopFiles.enabled
    readonly property bool shown: ready && desktopFiles.enabled && desktopFiles.countdownEnabled
    SettingsGroup {
        title: Language.tr("Cuentas regresivas", "Countdowns")
        SettingsRow {
            objectName: "countdown-row"
            title: Language.tr("Widget de TickTick", "TickTick widget")
            detail: page.desktopOff ? Language.tr("Activa antes el widget de escritorio, en Escritorio", "Turn on the desktop widget first, in Desktop")
                : page.desktopFiles?.countdownMessage || Language.tr("Tus cuentas regresivas sobre el fondo de pantalla, junto a los iconos", "Your countdowns over the wallpaper, next to the icons")
            DesktopSwitch {
                objectName: "countdown-switch"
                anchors.verticalCenter: parent.verticalCenter
                enabled: page.ready && !page.desktopOff
                checked: page.shown
                onToggled: {
                    page.desktopFiles.setCountdownEnabled(checked);
                    checked = Qt.binding(() => page.shown);
                }
                Accessible.name: Language.tr("Widget de TickTick", "TickTick widget")
            }
        }
        CountdownStyles {
            objectName: "countdown-styles"
            visible: page.shown
            desktopFiles: page.desktopFiles
        }
        SettingsRow {
            visible: page.shown
            title: Language.tr("Tamaño del widget", "Widget size")
            SettingsCombo {
                objectName: "countdown-size"
                options: Countdowns.choices(Object.keys(Countdowns.SIZES), Countdowns.sizeLabel, Language)
                value: page.desktopFiles?.countdownSize ?? "normal"
                onPicked: v => page.desktopFiles.setCountdownSize(v)
            }
        }
        WidgetMonitorRow {
            visible: page.shown && names.length > 1
            desktopFiles: page.desktopFiles
            widget: "countdowns"
            title: Language.tr("Monitor", "Monitor")
            detail: Language.tr("El general se elige en Escritorio", "The general one is chosen in Desktop")
        }
    }
    SettingsGroup {
        visible: page.shown && page.desktopFiles.countdowns.length > 0
        title: Language.tr("Qué cuentas se ven", "Which countdowns are shown")
        detail: Language.tr("Se crean y se editan en TickTick", "They are created and edited in TickTick")
        Repeater {
            model: page.shown ? page.desktopFiles.countdowns : []
            SettingsRow {
                id: countdown
                required property var modelData
                title: modelData.name
                detail: Countdowns.remaining(modelData, Language) + " · " + Countdowns.dayText(modelData, Language, true)
                DesktopSwitch {
                    objectName: "countdown-visible-" + countdown.modelData.id
                    anchors.verticalCenter: parent.verticalCenter
                    checked: !page.desktopFiles.countdownHidden.includes(countdown.modelData.id)
                    onToggled: {
                        page.desktopFiles.setCountdownVisible(countdown.modelData.id, checked);
                        checked = Qt.binding(() => !page.desktopFiles.countdownHidden.includes(countdown.modelData.id));
                    }
                    Accessible.name: countdown.modelData.name
                }
            }
        }
    }
}
