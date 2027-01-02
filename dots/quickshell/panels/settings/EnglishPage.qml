pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../../core"
import "../../widgets"
import "../../services/English.js" as Logic

// The vocabulary widget of the desktop.
SettingsPage {
    id: page
    property var desktopFiles: null
    readonly property bool ready: !!desktopFiles && desktopFiles.preferencesReady && !!desktopFiles.english
    readonly property bool desktopOff: ready && !desktopFiles.enabled
    readonly property bool shown: ready && desktopFiles.enabled && desktopFiles.widgetEnabled("english")
    readonly property var english: ready ? desktopFiles.english : null

    function choices(list, label) { return list.map(value => ({value: value, label: label(value, Language)})); }
    function set(patch) { desktopFiles.updateWidget("english", patch); }

    SettingsGroup {
        title: Language.tr("Vocabulario", "Vocabulary")
        SettingsRow {
            title: Language.tr("Widget de vocabulario", "Vocabulary widget")
            detail: page.desktopOff ? Language.tr("Activa antes el widget de escritorio, en Escritorio", "Turn on the desktop widget first, in Desktop")
                : Language.tr("Las palabras de tus apuntes en cada idioma, sobre el fondo de pantalla", "The words from your notes in each language, over the wallpaper")
            DesktopSwitch {
                objectName: "english-switch"
                anchors.verticalCenter: parent.verticalCenter
                enabled: page.ready && !page.desktopOff
                checked: page.shown
                onToggled: {
                    page.desktopFiles.setWidgetEnabled("english", checked);
                    checked = Qt.binding(() => page.shown);
                }
                Accessible.name: Language.tr("Widget de vocabulario", "Vocabulary widget")
            }
        }
        EnglishStyles {
            visible: page.shown
            desktopFiles: page.desktopFiles
        }
    }
    SettingsGroup {
        visible: page.shown
        title: Language.tr("Palabras", "Words")
        SettingsRow {
            visible: page.english?.mixed ?? false
            title: Language.tr("Qué mostrar", "What to show")
            SettingsCombo {
                objectName: "english-group"
                options: page.choices(Logic.GROUPS, Logic.groupLabel)
                value: page.english?.group ?? "all"
                onPicked: v => page.set({group: v})
            }
        }
        SettingsRow {
            visible: page.english?.look === "card" && !!(page.english.review || page.english.reviewError)
            title: Language.tr("Palabras nuevas al día", "New words a day")
            // Without the program the card only shows words, and here is why.
            detail: page.english?.reviewError || Language.tr("Las que ya has visto vuelven solas, justo antes de que las olvides", "The ones already seen come back by themselves, just before you forget them")
            SettingsCombo {
                visible: !page.english?.reviewError
                objectName: "english-new"
                options: {
                    const own = page.english?.review?.settings?.new ?? 5;
                    const list = Logic.FRESH.includes(own) ? Logic.FRESH : Logic.FRESH.concat([own]).sort((a, b) => a - b);
                    return list.map(count => ({value: count, label: count ? String(count) : Language.tr("Ninguna", "None")}));
                }
                value: page.english?.review?.settings?.new ?? 5
                onPicked: v => page.english.setNew(v)
            }
        }
        SettingsRow {
            // The list lasts a day.
            visible: page.english?.look !== "list"
            title: Language.tr("Cambiar de palabra", "Change the word")
            detail: page.english?.look === "card" && !page.english.reviewError ? Language.tr("Al hojear las que ya conoces; lo que se pregunta espera a tu respuesta", "While looking through the ones you know; what is asked waits for your answer")
                : Language.tr("Ninguna se repite hasta que han salido todas", "None comes back until all have appeared")
            SettingsCombo {
                objectName: "english-period"
                options: page.choices(Logic.PERIODS, Logic.periodLabel)
                value: page.english?.period ?? 60
                onPicked: v => page.set({period: v})
            }
        }
    }
    SettingsGroup {
        visible: page.shown
        title: Language.tr("Apuntes", "Notes")
        detail: Language.tr("Una fila por palabra, bajo «## Palabras» o «## Words»: palabra (/ipa/) = significado, e.g. ejemplo. Un phrasal verb lleva [phr v] delante del significado. Si la palabra cambia de forma en el ejemplo, márcala ==así==", "One row per word, under “## Words”: word (/ipa/) = meaning, e.g. example. A phrasal verb has [phr v] before its meaning. If the word takes another form in the example, mark it ==like this==")
        SettingsRow {
            title: Language.tr("Archivo", "File")
            detail: page.english?.message || Language.tr((page.english?.words.length ?? 0) + " para mostrar; los cambios se ven al guardarlo", (page.english?.words.length ?? 0) + " to show; changes appear when it is saved")
            TextField {
                id: path
                objectName: "english-file"
                width: 250
                height: 32
                anchors.verticalCenter: parent.verticalCenter
                text: page.english?.shownFile ?? ""
                color: Theme.text
                font.family: Appearance.uiFont
                font.pixelSize: 12
                selectByMouse: true
                Accessible.name: Language.tr("Archivo de los apuntes", "Notes file")
                background: Rectangle {
                    radius: DesktopStyle.i3 ? 0 : 8
                    color: Appearance.control
                    border.color: path.activeFocus ? Theme.accent : Appearance.divider
                }
                // Empty goes back to the usual one.
                onEditingFinished: {
                    const value = text.trim().replace(/^file:\/\//, "");
                    if (value !== page.english.shownFile)
                        page.set({file: value});
                    text = Qt.binding(() => page.english?.shownFile ?? "");
                }
            }
            DesktopButton {
                objectName: "english-open"
                anchors.verticalCenter: parent.verticalCenter
                text: Language.tr("Abrir", "Open")
                onClicked: page.english.openFile()
            }
        }
    }
}
