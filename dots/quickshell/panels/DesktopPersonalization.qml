pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"
import "settings"
import "settings/SettingsCatalog.js" as Catalog

// The Settings window's content: sections in the sidebar, a breadcrumb with a
// back arrow, and one page at a time. `path` is "section" (its list of
// subpages) or "section/page". Pages are only built while they are shown.
Item {
    id: page
    property string path: "personalization"
    // BarDefaultsReport.report() groups for the top bar page.
    property var barReport: []
    property var desktopFiles: null
    property var sunset: null
    property var light: null
    property var universal: null
    property var searchEngines: []
    // The window's corner radius; the sidebar rounds the same way.
    property real radius: DesktopStyle.i3 ? 0 : 16
    readonly property string section: path.split("/")[0]
    readonly property string subpage: path.split("/")[1] || ""
    readonly property var sectionInfo: Catalog.section(section)
    readonly property var pageInfo: Catalog.page(path)
    readonly property bool controlsActive: path === "personalization/controls" && !searching
    readonly property bool barActive: path === "personalization/bar" && !searching
    readonly property bool locationsActive: path === "personalization/locations" && !searching
    readonly property bool searching: search.text.trim() !== ""
    readonly property var results: Catalog.search(search.text, Language.english)
    property alias contentItem: body
    property alias searchField: search
    signal navigateRequested(string path)
    signal barEditRequested(var edit, var value)
    signal moveRequested()
    signal closeRequested()
    readonly property int sidebarWidth: width < 740 ? 172 : 212

    function tr(pair) {
        return Catalog.text(pair, Language.english);
    }
    function open(target) {
        search.clear();
        navigateRequested(Catalog.normalize(target));
    }
    function back() {
        if (searching)
            search.clear();
        else if (pageInfo?.parent)
            navigateRequested(section + "/" + pageInfo.parent);
        else if (subpage && sectionInfo.pages.length > 1)
            navigateRequested(section);
        else
            return false;
        return true;
    }

    // One rounded shape with its right corners clipped off: squaring them
    // with a second rectangle doubled the translucent tint into a stripe.
    Item {
        width: page.sidebarWidth
        height: parent.height
        clip: true
        Rectangle {
            width: parent.width + radius
            height: parent.height
            radius: page.radius
            color: Theme.alpha(Theme.accent, DesktopStyle.deepin ? (Appearance.light ? .13 : .08) : (Appearance.light ? .09 : .07))
        }
        MouseArea {
            objectName: "desktop-settings-sidebar-titlebar"
            width: parent.width
            height: 64
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            onPressed: page.moveRequested()
        }
        Text { x: 22; y: 24; text: "settings"; font.family: "Material Symbols Rounded"; font.pixelSize: 30; color: Theme.text }
        Text { x: 62; y: 30; text: Language.tr("Ajustes", "Settings"); font.family: Appearance.uiFont; font.pixelSize: 17; font.bold: true; color: Theme.text }
        TextField {
            id: search
            objectName: "personalization-search"
            x: 14
            y: 76
            width: parent.width - 28
            height: 34
            placeholderText: Language.tr("Buscar", "Search")
            color: Theme.text
            placeholderTextColor: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 12
            leftPadding: 32
            rightPadding: 12
            selectByMouse: true
            Keys.onEscapePressed: event => {
                if (text) clear(); else event.accepted = false;
            }
            Keys.onReturnPressed: if (page.results.length) page.open(page.results[0].path)
            background: Rectangle {
                radius: DesktopStyle.i3 ? 0 : 8
                color: Theme.alpha(Theme.background, .65)
                border.width: search.activeFocus ? 1 : 0
                border.color: Theme.accent
                Text { x: 9; anchors.verticalCenter: parent.verticalCenter; text: "search"; font.family: "Material Symbols Rounded"; font.pixelSize: 17; color: Theme.muted }
            }
        }
        Column {
            x: 12
            y: 128
            width: parent.width - 24
            spacing: 6
            Repeater {
                model: Catalog.sections
                AbstractButton {
                    id: nav
                    required property var modelData
                    readonly property bool active: !page.searching && page.section === modelData.id
                    width: parent.width
                    height: 40
                    objectName: "desktop-nav-" + modelData.id
                    Accessible.name: page.tr(modelData.title)
                    hoverEnabled: true
                    onClicked: page.open(modelData.id)
                    background: Rectangle { radius: DesktopStyle.i3 ? 0 : 9; color: nav.active ? Theme.accent : nav.hovered ? Appearance.hover : "transparent" }
                    contentItem: Item {
                        Text { x: 10; anchors.verticalCenter: parent.verticalCenter; text: nav.modelData.icon; color: nav.active ? Appearance.menuAccentInk : Theme.muted; font.family: "Material Symbols Rounded"; font.pixelSize: 21 }
                        Text { x: 40; width: parent.width - 44; anchors.verticalCenter: parent.verticalCenter; text: page.tr(nav.modelData.title); elide: Text.ElideRight; color: nav.active ? Appearance.menuAccentInk : Theme.text; font.family: Appearance.uiFont; font.pixelSize: 13 }
                    }
                }
            }
        }
    }

    Item {
        id: body
        objectName: "desktop-settings-content"
        x: page.sidebarWidth
        width: page.width - x
        height: parent.height

        MouseArea {
            objectName: "desktop-settings-titlebar"
            width: parent.width - 58
            height: 64
            cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            onPressed: page.moveRequested()
        }
        Row {
            id: crumbs
            x: 18
            y: 22
            height: 30
            spacing: 6
            DesktopButton {
                id: backButton
                objectName: "desktop-settings-back"
                readonly property bool available: page.searching || (page.subpage !== "" && page.sectionInfo.pages.length > 1)
                anchors.verticalCenter: parent.verticalCenter
                width: 30
                height: 30
                leftPadding: 0
                rightPadding: 0
                flat: true
                enabled: available
                opacity: available ? 1 : .35
                text: "chevron_left"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 22
                onClicked: page.back()
                Accessible.name: Language.tr("Atrás", "Back")
            }
            AbstractButton {
                id: sectionCrumb
                readonly property bool link: !page.searching && page.subpage !== "" && page.sectionInfo.pages.length > 1
                anchors.verticalCenter: parent.verticalCenter
                height: 30
                hoverEnabled: link
                enabled: link
                onClicked: page.open(page.section)
                contentItem: Text {
                    objectName: "desktop-settings-crumb-section"
                    text: page.searching ? Language.tr("Resultados de búsqueda", "Search results") : page.tr(page.sectionInfo.title)
                    color: sectionCrumb.link ? (sectionCrumb.hovered ? Theme.text : Theme.muted) : Theme.accent
                    verticalAlignment: Text.AlignVCenter
                    font.family: Appearance.uiFont
                    font.pixelSize: 16
                }
                background: Item {}
            }
            Text {
                visible: sectionCrumb.link
                anchors.verticalCenter: parent.verticalCenter
                text: "/"
                color: Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 16
            }
            // A page inside another one shows it on the way.
            AbstractButton {
                id: parentCrumb
                readonly property var info: page.searching || !page.pageInfo?.parent ? null : Catalog.page(page.section + "/" + page.pageInfo.parent)
                objectName: "desktop-settings-crumb-parent"
                visible: !!info
                anchors.verticalCenter: parent.verticalCenter
                text: info ? page.tr(info.title) : ""
                onClicked: page.back()
                contentItem: Text {
                    text: parentCrumb.text + "  /"
                    color: parentCrumb.hovered ? Theme.text : Theme.muted
                    font.family: Appearance.uiFont
                    font.pixelSize: 16
                }
                background: Item {}
            }
            Text {
                objectName: "desktop-settings-crumb-page"
                visible: sectionCrumb.link
                anchors.verticalCenter: parent.verticalCenter
                text: page.pageInfo ? page.tr(page.pageInfo.title) : ""
                color: Theme.accent
                font.family: Appearance.uiFont
                font.pixelSize: 16
            }
        }
        DesktopButton {
            objectName: "desktop-settings-close"
            x: parent.width - width - 18
            y: 22
            width: 32
            height: 30
            // The default 10 px padding left no room for the glyph.
            leftPadding: 0
            rightPadding: 0
            flat: true
            text: "close"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 18
            onClicked: page.closeRequested()
            Accessible.name: Language.tr("Cerrar", "Close")
        }

        Item {
            id: stage
            visible: !page.controlsActive
            x: 26
            y: 70
            width: parent.width - 52
            height: parent.height - y
            readonly property string key: page.searching ? "?" : page.path
            property int depth: page.searching ? 2 : page.subpage ? 1 : 0
            property int shownDepth: 0
            ViewSlide {
                key: stage.key
                forward: stage.depth >= stage.shownDepth
                // ViewSlide reads `forward` first; remember the new depth afterwards.
                onKeyChanged: Qt.callLater(() => stage.shownDepth = stage.depth)
            }

            // Search results across every page.
            SettingsPage {
                objectName: "settings-search-results"
                anchors.fill: parent
                visible: page.searching
                Column {
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: page.results
                        SettingsLink {
                            required property var modelData
                            objectName: "settings-result-" + modelData.path
                            symbol: modelData.icon
                            title: modelData.title
                            detail: modelData.detail
                            onClicked: page.open(modelData.path)
                        }
                    }
                }
                Text {
                    visible: page.results.length === 0
                    text: Language.tr("Sin coincidencias", "No matches")
                    color: Theme.muted
                    font.family: Appearance.uiFont
                    font.pixelSize: 12
                }
            }

            // A section's landing page: one card per subpage.
            SettingsPage {
                objectName: "settings-section-" + page.section
                anchors.fill: parent
                visible: !page.searching && page.subpage === ""
                Column {
                    width: parent.width
                    spacing: 8
                    Repeater {
                        model: page.sectionInfo.pages.filter(p => !p.parent)
                        SettingsLink {
                            required property var modelData
                            objectName: "settings-link-" + modelData.id
                            symbol: modelData.icon
                            title: page.tr(modelData.title)
                            detail: page.tr(modelData.detail)
                            value: modelData.id === "colors" ? Theme.displayName
                                : modelData.id === "language" ? Language.displayName
                                : modelData.id === "theme" ? ({current: Language.tr("Actual", "Current"), bottom: Language.tr("Inferior", "Bottom"), deepin: "Deepin", kali: "Kali", i3: "i3"})[AppearanceSettings.desktopStyle] || ""
                                : ""
                            onClicked: page.open(page.section + "/" + modelData.id)
                        }
                    }
                }
            }

            BarDefaultsPage {
                objectName: "bar-defaults-page"
                anchors.fill: parent
                anchors.bottomMargin: 24
                visible: page.barActive
                groups: page.barReport.filter(group => group.id !== "controls")
                links: ["personalization/locations", "personalization/controls", "system/datetime"].map(path => Object.assign({path: path}, Catalog.page(path)))
                    .map(link => ({path: link.path, icon: link.icon, title: page.tr(link.title), detail: page.tr(link.detail)}))
                onLinkRequested: path => page.open(path)
                onEditRequested: (edit, value) => page.barEditRequested(edit, value)
            }

            Loader {
                id: pageLoader
                objectName: "settings-page-loader"
                anchors.fill: parent
                active: !page.searching && page.subpage !== "" && !["bar", "controls"].includes(page.subpage)
                sourceComponent: ({
                        display: displayPage,
                        profiles: profilesPage,
                        language: languagePage,
                        datetime: dateTimePage,
                        about: aboutPage,
                        account: accountPage,
                        theme: themePage,
                        colors: colorsPage,
                        desktop: desktopPage,
                        countdowns: countdownPage,
                        focus: focusPage,
                        english: englishPage,
                        wallpaper: wallpaperPage,
                        dock: dockPage,
                        effects: effectsPage,
                        layout: layoutPage,
                        strip: stripPage,
                        keyboard: keyboardPage,
                        mouse: mousePage,
                        gestures: gesturesPage,
                        sources: searchPage,
                        i3bar: i3BarPage,
                        locations: locationsPage
                    })[page.subpage] || null
            }
        }
    }

    Component {
        id: displayPage
        DisplayPage {
            sunset: page.sunset
            light: page.light
            onProfilesRequested: page.open("system/profiles")
        }
    }
    Component { id: profilesPage; DesktopProfilesPage {} }
    Component { id: languagePage; LanguagePage {} }
    Component { id: dateTimePage; DateTimePage {} }
    Component { id: aboutPage; AboutPage {} }
    Component { id: accountPage; AccountPage {} }
    Component {
        id: locationsPage
        BarDefaultsPage {
            groups: page.barReport.filter(group => group.id === "controls")
            onEditRequested: (edit, value) => page.barEditRequested(edit, value)
        }
    }
    Component { id: themePage; ThemePage { onI3OptionsRequested: page.open("personalization/i3bar") } }
    Component { id: colorsPage; ColorsPage {} }
    Component { id: desktopPage; DesktopPage { desktopFiles: page.desktopFiles; onWidgetOptionsRequested: id => page.open("personalization/" + id) } }
    Component { id: countdownPage; CountdownPage { desktopFiles: page.desktopFiles } }
    Component { id: englishPage; EnglishPage { desktopFiles: page.desktopFiles } }
    Component { id: focusPage; FocusPage { desktopFiles: page.desktopFiles } }
    Component { id: wallpaperPage; WallpaperPage {} }
    Component { id: dockPage; DockPage {} }
    Component { id: stripPage; StagePage {} }
    Component { id: gesturesPage; GesturesPage {} }
    Component { id: i3BarPage; I3BarPage {} }
    Component { id: searchPage; SearchPage { universal: page.universal; engines: page.searchEngines } }
    Component {
        id: effectsPage
        HyprOptionsPage {
            Component.onCompleted: HyprSettings.refresh()
            groups: [
                {title: Language.tr("Forma", "Shape"), keys: ["decoration.rounding", "general.border_size", "general.gaps_in", "general.gaps_out"]},
                {title: Language.tr("Transparencia y desenfoque", "Transparency and blur"), keys: ["decoration.active_opacity", "decoration.inactive_opacity", "decoration.blur.enabled", "decoration.blur.size", "decoration.blur.passes"]},
                {title: Language.tr("Sombras y atenuación", "Shadows and dimming"), keys: ["decoration.shadow.enabled", "decoration.dim_inactive", "decoration.dim_strength"]},
                {title: Language.tr("Movimiento", "Motion"), keys: ["animations.enabled"]}
            ]
            trail: SettingsGroup {
                title: Language.tr("Botones de la barra de título", "Title-bar buttons")
                SettingsRow {
                    title: Language.tr("Posición de los botones", "Button position")
                    detail: Language.tr("A la derecha: minimizar, maximizar y cerrar. A la izquierda: cerrar, minimizar y maximizar. Las apps abiertas lo siguen al reabrirlas; Zen al reiniciarlo.", "On the right: minimize, maximize and close. On the left: close, minimize and maximize. Open apps follow when reopened; Zen at its next start.")
                    SettingsCombo {
                        objectName: "window-buttons-side"
                        enabled: HyprSettings.stateReady
                        options: [
                            {value: "right", label: Language.tr("Derecha", "Right")},
                            {value: "left", label: Language.tr("Izquierda", "Left")}
                        ]
                        value: HyprSettings.windowButtonsSide
                        onPicked: v => HyprSettings.setWindowButtonsSide(v)
                    }
                }
                SettingsRow {
                    title: Language.tr("Mostrar solo el símbolo del botón señalado", "Show only the pointed button's symbol")
                    detail: Language.tr("Por defecto el plugin muestra los tres símbolos al señalar cualquiera. Activa un plugin parcheado que muestra solo el del botón bajo el cursor. Las apps GTK y GNOME lo siguen al volver a abrirlas.", "By default the plugin shows all three symbols when you point at any button. This loads a patched plugin that shows only the one under the cursor. GTK and GNOME apps follow it when reopened.")
                    DesktopSwitch {
                        objectName: "hyprbar-individual-hover"
                        anchors.verticalCenter: parent.verticalCenter
                        checked: HyprSettings.hyprbarIndividualHover
                        enabled: HyprSettings.stateReady && !HyprSettings.hyprbarBusy
                        onToggled: HyprSettings.setHyprbarOption("hyprbarsIndividualHover", checked)
                    }
                }
                SettingsRow {
                    title: Language.tr("Botones con relieve", "Glossy buttons")
                    detail: Language.tr("Dibuja los botones con sombra, degradado y brillo. Activa un plugin parcheado.", "Draws the buttons with a shadow, gradient and gloss. This loads a patched plugin.")
                    DesktopSwitch {
                        objectName: "hyprbar-glossy-buttons"
                        anchors.verticalCenter: parent.verticalCenter
                        checked: HyprSettings.hyprbarGlossy
                        enabled: HyprSettings.stateReady && !HyprSettings.hyprbarBusy
                        onToggled: HyprSettings.setHyprbarOption("hyprbarsGlossyButtons", checked)
                    }
                }
            }
        }
    }
    Component {
        id: layoutPage
        HyprOptionsPage {
            Component.onCompleted: HyprSettings.refresh()
            // The default for workspaces nobody chose a layout for; the bar's
            // layout indicator shows it too.
            lead: SettingsGroup {
                title: Language.tr("Workspaces", "Workspaces")
                SettingsRow {
                    title: Language.tr("Layout por defecto", "Default layout")
                    detail: Language.tr("El que usan los workspaces mientras no elijas otro en la barra", "Used by workspaces until you pick another one in the bar")
                    SettingsCombo {
                        objectName: "default-workspace-layout"
                        enabled: HyprSettings.stateReady
                        options: [
                            {value: "auto", label: Language.tr("Flotante (cascada)", "Floating (cascade)")},
                            {value: "beside", label: Language.tr("Flotante junto al widget", "Floating beside the widget")},
                            {value: "dwindle", label: Language.tr("Dwindle · mosaico", "Dwindle · tiling")},
                            {value: "scrolling", label: Language.tr("Scrolling · columnas", "Scrolling · columns")},
                            {value: "master", label: Language.tr("Master · principal y pila", "Master · main and stack")},
                            {value: "monocle", label: Language.tr("Monocle · una ventana", "Monocle · one window")}
                        ].filter(option => option.value !== "beside" || HyprSettings.defaultLayout === "beside" || Object.keys(WidgetSpace.spaces).length > 0)
                        value: HyprSettings.defaultLayout
                        onPicked: v => HyprSettings.setDefaultLayout(v)
                    }
                }
            }
            groups: [
                {title: Language.tr("Distribución", "Layout"), keys: ["scrolling.column_width"]},
                {title: Language.tr("Ventanas flotantes", "Floating windows"), keys: ["general.snap.enabled", "general.resize_on_border"]},
                {title: Language.tr("Foco", "Focus"), keys: ["misc.focus_on_activate", "input.follow_mouse"]}
            ]
            // Free (floating) mode: how Snap fills the screen and what a full-screen window looks like.
            trail: SettingsGroup {
                title: Language.tr("Modo libre · pantalla completa", "Free mode · full screen")
                SettingsRow {
                    title: Language.tr("Snap sin márgenes", "Edge-to-edge Snap")
                    detail: Language.tr("Las ventanas ajustadas con Snap llenan su zona sin márgenes ni borde.", "Windows placed with Snap fill their zone with no margins or border.")
                    DesktopSwitch {
                        objectName: "snap-flush"
                        anchors.verticalCenter: parent.verticalCenter
                        checked: AppearanceSettings.snapFlush
                        enabled: AppearanceSettings.ready
                        onToggled: AppearanceSettings.setSnapFlush(checked)
                    }
                }
                SettingsRow {
                    title: Language.tr("Esquinas rectas en Snap", "Square corners in Snap")
                    detail: Language.tr("Las ventanas ajustadas, ocupen toda la pantalla o solo una parte, conservan sus esquinas redondeadas. Actívalo para que se vuelvan rectas. Solo cuenta con Snap sin márgenes.", "Snapped windows keep their rounded corners, whether they fill the whole screen or part of it. Turn this on to make them square. It only matters with edge-to-edge Snap.")
                    DesktopSwitch {
                        objectName: "snap-full-corners"
                        anchors.verticalCenter: parent.verticalCenter
                        checked: AppearanceSettings.snapFullCorners === "square"
                        enabled: AppearanceSettings.ready && AppearanceSettings.snapFlush
                        onToggled: AppearanceSettings.setSnapFullCorners(checked ? "square" : "rounded")
                    }
                }
            }
        }
    }
    Component {
        id: keyboardPage
        HyprOptionsPage {
            Component.onCompleted: HyprSettings.refresh()
            groups: [
                {title: Language.tr("Distribución", "Layout"), keys: ["input.kb_layout"]},
                {title: Language.tr("Repetición de teclas", "Key repeat"), keys: ["input.repeat_delay", "input.repeat_rate"]},
                {title: Language.tr("Otros", "Other"), keys: ["input.numlock_by_default"]}
            ]
        }
    }
    Component {
        id: mousePage
        HyprOptionsPage {
            Component.onCompleted: HyprSettings.refresh()
            groups: [
                {title: Language.tr("Puntero", "Pointer"), keys: ["input.sensitivity", "input.accel_profile", "input.left_handed"]},
                {title: Language.tr("Ratón", "Mouse"), keys: ["input.natural_scroll", "input.scroll_factor"]},
                {title: Language.tr("Panel táctil", "Touchpad"), keys: ["input.touchpad.tap_to_click", "input.touchpad.natural_scroll", "input.touchpad.disable_while_typing", "input.touchpad.scroll_factor"]},
                {title: Language.tr("Cursor", "Cursor"), keys: ["cursor.inactive_timeout", "cursor.hide_on_key_press"]}
            ]
        }
    }
}
