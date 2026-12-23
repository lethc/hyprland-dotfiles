pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../core"
import "../widgets"

AnimatedPopup {
    id: menu
    required property var barWindow
    property real positionX: 8
    anchor.window: barWindow
    anchor.rect.x: Math.max(6, Math.min(positionX, barWindow.width - implicitWidth - 6))
    anchor.rect.y: DesktopStyle.popupY(barWindow.height, implicitHeight, 6)
    implicitWidth: 246
    implicitHeight: content.implicitHeight + 12
    color: "transparent"
    visible: false

    MenuSurface {
        BarReveal { shown: menu.visible }
        anchors.fill: parent
        legacyRadius: 12
        Column {
            id: content
            x: 6
            y: 6
            width: parent.width - 12
            spacing: 2
            Text {
                width: parent.width
                height: 24
                leftPadding: 8
                text: Language.t("Color del nombre del workspace")
                color: Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 11
                verticalAlignment: Text.AlignVCenter
            }
            Repeater {
                model: [{mode: "neutral", label: Language.t("Neutro (blanco/negro)")}, {mode: "accent", label: Language.t("Acento del tema")}]
                Rectangle {
                    id: row
                    required property var modelData
                    readonly property bool selected: AppearanceSettings.workspaceNameMode === modelData.mode
                    width: content.width
                    height: 26
                    radius: DesktopStyle.i3 ? 0 : 4
                    color: Appearance.menuFill(mouse.containsMouse, mouse.containsMouse ? Appearance.hover : "transparent")
                    opacity: AppearanceSettings.ready ? 1 : 0.5
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: modelData.label
                    Accessible.checked: selected
                    Accessible.onPressAction: mouse.choose()
                    Text {
                        x: 5
                        anchors.verticalCenter: parent.verticalCenter
                        text: "check"
                        visible: row.selected
                        color: Appearance.menuInk(mouse.containsMouse, Theme.text)
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 15
                    }
                    Text {
                        x: 28
                        anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.label
                        color: Appearance.menuInk(mouse.containsMouse, Theme.text)
                        font.family: Appearance.uiFont
                        font.pixelSize: 12
                    }
                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        enabled: AppearanceSettings.ready
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        function choose() {
                            if (!AppearanceSettings.ready)
                                return;
                            AppearanceSettings.setWorkspaceNameMode(row.modelData.mode);
                            if (!AppearanceSettings.error)
                                menu.visible = false;
                        }
                        onClicked: choose()
                    }
                }
            }
            Rectangle {
                width: content.width - 12
                x: 6
                height: 1
                color: Appearance.divider
            }
            Text {
                width: content.width
                height: 24
                leftPadding: 8
                text: Language.t("Estilo del texto")
                color: Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 11
                verticalAlignment: Text.AlignVCenter
            }
            Repeater {
                model: (DesktopStyle.skyline ? [{key: "workspaceNameShown", label: Language.tr("Mostrar el número", "Show the number")}] : [])
                    .concat([{key: "workspaceNameBold", label: Language.t("Negrita")}, {key: "workspaceNameItalic", label: Language.t("Cursiva")}, {key: "workspaceNameOutline", label: Language.t("Contorno de las letras")}])
                Rectangle {
                    id: styleRow
                    required property var modelData
                    readonly property bool selected: AppearanceSettings[modelData.key]
                    width: content.width
                    height: 26
                    radius: DesktopStyle.i3 ? 0 : 4
                    color: Appearance.menuFill(styleMouse.containsMouse, styleMouse.containsMouse ? Appearance.hover : "transparent")
                    opacity: AppearanceSettings.ready ? 1 : 0.5
                    Accessible.role: Accessible.CheckBox
                    Accessible.name: modelData.label
                    Accessible.checked: selected
                    Accessible.onPressAction: styleMouse.toggle()
                    Text {
                        x: 5
                        anchors.verticalCenter: parent.verticalCenter
                        text: "check"
                        visible: styleRow.selected
                        color: Appearance.menuInk(styleMouse.containsMouse, Theme.text)
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 15
                    }
                    Text {
                        x: 28
                        anchors.verticalCenter: parent.verticalCenter
                        text: styleRow.modelData.label
                        color: Appearance.menuInk(styleMouse.containsMouse, Theme.text)
                        font.family: Appearance.uiFont
                        font.pixelSize: 12
                    }
                    MouseArea {
                        id: styleMouse
                        anchors.fill: parent
                        enabled: AppearanceSettings.ready
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        function toggle() {
                            AppearanceSettings.setWorkspaceNameStyle(styleRow.modelData.key, !styleRow.selected);
                        }
                        onClicked: toggle()
                    }
                }
            }
            Text {
                width: parent.width - 12
                leftPadding: 6
                visible: text.length > 0
                text: AppearanceSettings.error
                color: Theme.red
                font.family: Appearance.uiFont
                font.pixelSize: 11
                wrapMode: Text.Wrap
            }
        }
    }
}
