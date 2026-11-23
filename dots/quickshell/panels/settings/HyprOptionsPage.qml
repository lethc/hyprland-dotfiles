pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../widgets"

// A page built only from Hyprland options: groups = [{title, detail, keys}].
SettingsPage {
    id: page
    property var groups: []
    // Optional content shown above the option groups.
    property Component lead: null
    Text {
        visible: HyprSettings.error !== ""
        width: parent.width
        wrapMode: Text.WordWrap
        text: HyprSettings.error
        color: Theme.red
        font.family: "Google Sans Flex"
        font.pixelSize: 11
    }
    Loader {
        active: !!page.lead
        width: parent.width
        sourceComponent: page.lead
    }
    Repeater {
        model: page.groups
        SettingsGroup {
            id: group
            required property var modelData
            title: modelData.title
            detail: modelData.detail || ""
            Repeater {
                model: group.modelData.keys
                HyprOptionRow {
                    required property string modelData
                    key: modelData
                }
            }
        }
    }
    Text {
        width: parent.width
        wrapMode: Text.WordWrap
        text: Language.tr("Los cambios se aplican al momento y se conservan al reiniciar Hyprland.", "Changes apply at once and are kept when Hyprland restarts.")
        color: Theme.muted
        font.family: "Google Sans Flex"
        font.pixelSize: 11
    }
}
