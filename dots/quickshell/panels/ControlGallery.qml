pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

GlassSurface {
    id: gallery
    required property var provider
    property string outputName: ""
    property string hint: ""
    signal dragCancel()
    property bool dragEnabled: true
    property bool barOnly: false
    property bool doneButton: true
    property string category: "all"
    property string query: ""
    signal selected(string id)
    signal dragBegin(string id, var item, real x, real y)
    signal dragMove(var item, real x, real y)
    signal dragEnd(var item, real x, real y)
    signal closeRequested
    readonly property var entries: ControlCenter.catalog.filter(meta => (category === "all" || category === "unused" && (outputName ? !ControlCenter.inBar(meta.id,outputName) && !["panel","both"].includes(ControlCenter.location(meta.id)) : ControlCenter.location(meta.id)==="gallery") || meta.category === category) && (!query || [meta.name, meta.category].join(" ").toLocaleLowerCase().includes(query.toLocaleLowerCase())))
    radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 20)
    MouseArea {
        anchors.fill: parent
    }
    Row {
        x: 16
        y: 14
        width: parent.width - 32
        height: 30
        Text {
            width: parent.width - 28
            text: Language.tr("Galería de controles", "Control gallery")
            color: Theme.text
            font.family: Appearance.uiFont
            font.pixelSize: 18
            font.bold: true
        }
        ChoiceChip {
            width: 28
            text: "×"
            onClicked: gallery.closeRequested()
        }
    }
    TextField {
        id: search
        objectName: "control-gallery-search"
        x: 16
        y: 56
        width: parent.width - 32
        height: 36
        placeholderText: Language.tr("Buscar controles…", "Search controls…")
        color: Theme.text
        placeholderTextColor: Theme.muted
        font.family: Appearance.uiFont
        font.pixelSize: 13
        background: Rectangle {
            radius: DesktopStyle.i3 ? 0 : 12
            color: Appearance.control
        }
        onTextChanged: gallery.query = text
    }
    ListView {
        id: categories
        x: 12
        y: 106
        width: 142
        height: parent.height - y - 54
        model: ["all", "unused"].concat([...new Set(ControlCenter.catalog.map(c => c.category))])
        spacing: 3
        clip: true
        delegate: ChoiceChip {
            required property string modelData
            width: categories.width
            height: 32
            text: modelData === "all" ? Language.tr("Todos los controles", "All controls") : modelData === "unused" ? Language.tr("Sin usar", "Unused") : modelData
            chosen: gallery.category === modelData
            onClicked: gallery.category = modelData
        }
    }
    GridView {
        id: controls
        objectName: "control-gallery-grid"
        // The bar has its own strip at the right, inside the grid so the wheel also works over it.
        readonly property real room: width - 14
        x: 166
        y: 106
        width: parent.width - x - 6
        height: parent.height - y - 54
        cellWidth: room / Math.max(1, Math.floor(room / 148))
        cellHeight: 168
        model: gallery.entries
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {
            id: scroll
            objectName: "control-gallery-scroll"
            // Always in sight while there is more to see: drag it, or click the track to jump.
            readonly property bool held: pressed || hovered
            width: 12
            padding: 2
            minimumSize: .12
            policy: size < 1 ? ScrollBar.AlwaysOn : ScrollBar.AlwaysOff
            background: Rectangle {
                x: 2
                width: 8
                radius: DesktopStyle.i3 ? 0 : 4
                color: Appearance.control
                opacity: scroll.held ? 1 : .6
            }
            contentItem: Rectangle {
                implicitWidth: 8
                radius: DesktopStyle.i3 ? 0 : 4
                color: scroll.pressed ? Theme.accent : Theme.muted
                opacity: scroll.held ? 1 : .6
                Behavior on opacity { NumberAnimation { duration: 120 } }
            }
        }
        delegate: Item {
            id: choice
            required property var modelData
            width: controls.cellWidth
            height: controls.cellHeight
            ControlTile {
                objectName:"gallery-control-"+controlId
                readonly property string previewShape: ControlCenter.shape(controlId)
                x: (parent.width - width) / 2
                y: previewShape === "square" ? 2 : 24
                width: previewShape === "circle" ? 76 : 116
                height: previewShape === "circle" ? 76 : previewShape === "square" ? 108 : 64
                controlId: choice.modelData.id
                info: gallery.provider.dataFor(controlId)
                shape: previewShape
                previewOnly: true
                dragEnabled:gallery.dragEnabled
                onMenuRequested: gallery.selected(controlId)
                onDragBegin: (item, x, y) => gallery.dragBegin(controlId, item, x, y)
                onDragMove: (item, x, y) => gallery.dragMove(item, x, y)
                onDragEnd: (item, x, y) => gallery.dragEnd(item, x, y)
                onDragCanceled: gallery.dragCancel()
            }
            Text {
                x: 6
                objectName: "control-gallery-caption"
                y: 116
                height: 28
                wrapMode: Text.Wrap
                maximumLineCount: 2
                width: parent.width - 12
                text: choice.modelData.name
                elide: Text.ElideRight
                textFormat: Text.PlainText
                horizontalAlignment: Text.AlignHCenter
                color: Theme.text
                font.family: Appearance.uiFont
                font.pixelSize: 11
            }
            Text {
                x: 6
                y: 148
                height: 14
                elide: Text.ElideRight
                textFormat: Text.PlainText
                width: parent.width - 12
                text: gallery.outputName ? (ControlCenter.inBar(choice.modelData.id,gallery.outputName) ? Language.tr("En esta barra", "On this bar") : Language.tr("Añadir a ", "Add to ")+gallery.outputName) : ControlCenter.location(choice.modelData.id) === "gallery" ? Language.tr("Disponible", "Available") : ControlCenter.location(choice.modelData.id) === "both" ? Language.tr("Panel y barra", "Panel and bar") : ControlCenter.inBar(choice.modelData.id) ? Language.tr("En la barra", "In menu bar") : Language.tr("En el panel", "In panel")
                horizontalAlignment: Text.AlignHCenter
                color: Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 10
            }
        }
    }
    Text {
        x: 16
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 15
        width: parent.width - (gallery.doneButton ? 110 : 32)
        text: ControlCenter.error || gallery.hint || (gallery.barOnly ? Language.tr("Arrastra un control a la barra superior.", "Drag a control to the menu bar.") : Language.tr("Arrastra un control al panel o a la barra superior.", "Drag a control to the panel or menu bar."))
        wrapMode: Text.Wrap
        color: ControlCenter.error ? Theme.red : Theme.muted
        font.family: Appearance.uiFont
        font.pixelSize: 11
    }
    ChoiceChip {
        objectName: "control-gallery-done"
        visible: gallery.doneButton
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 14
        text: Language.tr("Listo", "Done")
        onClicked: gallery.closeRequested()
    }
}
