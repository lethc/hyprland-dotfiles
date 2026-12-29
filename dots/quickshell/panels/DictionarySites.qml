pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

// Buttons that open the word in the dictionaries whose text cannot be shown here.
Row {
    id: row
    // {name, url}, from scripts/universal_dictionary.py.
    property var sites: []
    signal opened(string url)
    spacing: 6
    Repeater {
        model: row.sites
        DesktopButton {
            required property var modelData
            required property int index
            objectName: "site-" + index
            text: modelData.name + " ↗"
            onClicked: row.opened(modelData.url)
            ToolTip.visible: hovered
            ToolTip.text: Language.tr("Abrir en el navegador", "Open in the browser") + (index ? "" : " (Ctrl+O)")
        }
    }
}
