pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// Other palettes from the same wallpaper, as on Android: the first is the automatic choice
// (marked with a small "A"), the rest start from other colours of the image.
Flow {
    id: variants
    property int thumbWidth: 58
    property int thumbHeight: 44
    spacing: 8

    Repeater {
        model: Theme.adaptiveVariants

        Rectangle {
            id: variant
            required property var modelData
            required property int index
            readonly property bool chosen: Theme.adaptiveVariant === index
            objectName: "adaptive-variant-" + index
            width: variants.thumbWidth
            height: variants.thumbHeight
            radius: DesktopStyle.i3 ? 0 : 8
            color: "transparent"
            border.width: chosen ? 2 : variantMouse.containsMouse ? 1 : 0
            border.color: chosen ? Theme.accent : Appearance.hairline
            Accessible.role: Accessible.RadioButton
            Accessible.checked: chosen
            Accessible.name: index === 0 ? Language.tr("Automático", "Automatic") : Language.tr("Alternativa ", "Alternative ") + index

            PaletteSwatch {
                anchors.centerIn: parent
                width: parent.width - 8
                height: parent.height - 8
                preview: variant.modelData
            }
            Rectangle {
                visible: variant.index === 0
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 1
                width: 15
                height: 15
                radius: DesktopStyle.i3 ? 0 : 7.5
                color: variant.modelData.accent
                Text {
                    anchors.centerIn: parent
                    text: "A"
                    color: variant.modelData.background
                    font.family: Appearance.uiFont
                    font.pixelSize: 9
                    font.bold: true
                }
            }
            MouseArea {
                id: variantMouse
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                enabled: !Theme.busy && !variant.chosen
                hoverEnabled: true
                onClicked: Theme.setAdaptiveVariant(variant.index)
            }
        }
    }
}
