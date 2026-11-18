pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"

SettingsPage {
    id: page
    property var universal: null
    property var engines: []
    readonly property var sources: [
        {id: "apps", icon: "apps", title: Language.tr("Aplicaciones", "Applications")},
        {id: "files", icon: "description", title: Language.tr("Archivos", "Files")},
        {id: "actions", icon: "bolt", title: Language.tr("Acciones del sistema", "System actions")},
        {id: "clipboard", icon: "content_paste", title: Language.tr("Portapapeles", "Clipboard")},
        {id: "bookmarks", icon: "bookmark", title: Language.tr("Marcadores", "Bookmarks")},
        {id: "config", icon: "settings", title: Language.tr("Archivos de configuración", "Configuration files")},
        {id: "herdr", icon: "terminal", title: "Herdr"},
        {id: "web", icon: "travel_explore", title: Language.tr("Búsqueda web", "Web search")},
        {id: "online", icon: "cloud", title: Language.tr("Respuestas en línea", "Online answers"), detail: Language.tr("Clima, divisas y diccionario", "Weather, currencies and dictionary")}
    ]
    SettingsGroup {
        title: Language.tr("Fuentes de resultados", "Result sources")
        detail: Language.tr("Qué busca el buscador universal mientras escribes", "What universal search looks through while you type")
        Repeater {
            model: page.sources
            SettingsRow {
                id: source
                required property var modelData
                title: modelData.title
                detail: modelData.detail || ""
                DesktopSwitch {
                    objectName: "search-source-" + source.modelData.id
                    anchors.verticalCenter: parent.verticalCenter
                    enabled: !!page.universal && page.universal.preferencesReady
                    checked: !!page.universal && page.universal.enabledSources.includes(source.modelData.id)
                    onToggled: if (checked !== page.universal.enabledSources.includes(source.modelData.id)) page.universal.toggleSource(source.modelData.id)
                }
            }
        }
    }
    SettingsGroup {
        title: Language.tr("Web", "Web")
        SettingsRow {
            title: Language.tr("Motor de búsqueda", "Search engine")
            detail: Language.tr("Se usa en el buscador y en el menú de búsqueda web", "Used by search and the web search menu")
            SettingsCombo {
                enabled: AppearanceSettings.ready
                options: page.engines
                value: AppearanceSettings.webSearchEngine
                onPicked: v => AppearanceSettings.setWebSearchEngine(v)
            }
        }
        SettingsRow {
            title: Language.tr("Moneda de destino", "Target currency")
            detail: Language.tr("Por ejemplo «$10» se convierte a soles; escribe «10 usd to eur» para otra", "For example “$10” converts to soles; type “10 usd to eur” for another")
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: "PEN"
                color: Theme.muted
                font.family: "Google Sans Flex"
                font.pixelSize: 12
            }
        }
    }
    SettingsGroup {
        title: Language.tr("Índice de archivos", "File index")
        SettingsRow {
            title: Language.tr("Volver a indexar", "Rebuild the index")
            detail: Language.tr("Busca de nuevo los archivos de tu carpeta personal", "Scans your home folder again")
            DesktopButton {
                anchors.verticalCenter: parent.verticalCenter
                enabled: !!page.universal
                text: page.universal?.indexing ? Language.tr("Indexando…", "Indexing…") : Language.tr("Indexar", "Rebuild")
                onClicked: page.universal.reindex()
            }
        }
    }
}
