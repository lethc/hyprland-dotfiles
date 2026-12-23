pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../../core"
import "../../widgets"

// Which kinds of file "Group by type" gathers into a collection.
Item {
    id: row
    property var desktopFiles: null
    readonly property var kinds: [
        {id: "documents", text: Language.tr("Documentos", "Documents")},
        {id: "pictures", text: Language.tr("Imágenes", "Pictures")},
        {id: "videos", text: Language.tr("Vídeos", "Videos")},
        {id: "music", text: Language.tr("Música", "Music")},
        {id: "folders", text: Language.tr("Carpetas", "Folders")},
        {id: "apps", text: Language.tr("Aplicaciones", "Apps")},
        {id: "others", text: Language.tr("Otros", "Others")}
    ]
    width: parent ? parent.width : 0
    height: grid.y + grid.height + 8

    Rectangle {
        x: 14
        width: parent.width - 28
        height: 1
        color: Appearance.divider
    }
    Text {
        x: 16
        y: 14
        text: Language.tr("Qué se agrupa", "What is grouped")
        color: Theme.text
        font.family: Appearance.uiFont
        font.pixelSize: 13
    }
    Grid {
        id: grid
        x: 8
        y: 38
        width: parent.width - 16
        columns: Math.max(2, Math.min(4, Math.floor(width / 140)))
        Repeater {
            model: row.kinds
            CheckBox {
                id: box
                required property var modelData
                objectName: "desktop-category-" + modelData.id
                width: grid.width / grid.columns
                height: 32
                text: modelData.text
                checked: !!row.desktopFiles?.categories[modelData.id]
                onToggled: {
                    row.desktopFiles.setCategory(modelData.id, checked);
                    // Only the saved state is shown.
                    checked = Qt.binding(() => !!row.desktopFiles?.categories[modelData.id]);
                }
                indicator: Rectangle {
                    x: 8
                    anchors.verticalCenter: parent.verticalCenter
                    width: 16
                    height: 16
                    radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 2 : 4)
                    color: box.checked ? Theme.accent : "transparent"
                    border.width: box.activeFocus ? 2 : box.checked ? 0 : 1.5
                    border.color: box.activeFocus ? Theme.text : Theme.muted
                    Text {
                        anchors.centerIn: parent
                        visible: box.checked
                        text: "check"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 14
                        font.bold: true
                        color: Theme.onAccent
                    }
                }
                contentItem: Text {
                    leftPadding: 32
                    verticalAlignment: Text.AlignVCenter
                    text: box.text
                    elide: Text.ElideRight
                    font.family: Appearance.uiFont
                    font.pixelSize: 13
                    color: Theme.text
                }
            }
        }
    }
}
