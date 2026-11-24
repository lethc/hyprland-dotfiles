pragma ComponentBehavior: Bound
import QtQuick
import "../widgets"
import "../core"

// A menu inside the launcher's existing layer surface, retaining keyboard focus
// in search and avoiding a second Wayland grab for keyboard-opened launchers.
MenuSurface {
    id: menu

    property var app: null
    required property var boundsItem
    required property var dockState
    readonly property bool excludedFromRecents: app ? dockState.isRecentExcluded(app.id) : false
    readonly property bool inDock: app ? dockState.pins.includes(app.id) : false
    readonly property bool inLauncher: app ? launcherState.isPinned(app) : false
    required property var launcherState
    property real positionX: 0
    property real positionY: 0

    function open(application, px, py) {
        app = application;
        positionX = px;
        positionY = py;
        visible = true;
    }

    border.width: 0
    border.color: Appearance.hairline
    color: Appearance.panel
    height: content.implicitHeight + 12
    objectName: "launcher-app-menu"
    legacyRadius: 12
    visible: false
    width: Math.min(260, boundsItem.width - 16)
    x: Math.max(8, Math.min(positionX, boundsItem.width - width - 8))
    y: Math.max(8, Math.min(positionY, boundsItem.height - height - 8))

    Column {
        id: content

        spacing: 2
        width: parent.width - 12
        x: 6
        y: 6

        Text {
            color: Theme.muted
            elide: Text.ElideRight
            font.family: Appearance.uiFont
            font.pixelSize: 12
            height: 24
            leftPadding: 8
            text: menu.app?.name || Language.t("Aplicación")
            textFormat: Text.PlainText
            verticalAlignment: Text.AlignVCenter
            width: parent.width
        }
        Repeater {
            model: [
                {
                    action: "launcher",
                    label: menu.inLauncher ? Language.t("Quitar del launcher") : Language.t("Fijar en el launcher"),
                    icon: "keep"
                },
                {
                    action: "dock",
                    label: menu.inDock ? Language.t("Quitar del dock") : Language.t("Fijar en el dock"),
                    icon: "dock_to_bottom"
                },
                {
                    action: "recent",
                    label: menu.excludedFromRecents ? Language.t("Mostrar en recientes") : Language.t("Excluir de recientes"),
                    icon: menu.excludedFromRecents ? "visibility" : "visibility_off"
                }
            ]

            Rectangle {
                id: option

                required property var modelData
                readonly property bool usable: modelData.action === "launcher" || !!menu.dockState.ready

                color: mouse.containsMouse && usable ? Theme.accent : "transparent"
                height: 24
                radius: DesktopStyle.i3 ? 0 : 6
                width: content.width

                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 8
                    x: 8

                    Text {
                        color: Appearance.menuInk(mouse.containsMouse && option.usable, mouse.containsMouse && option.usable ? Theme.onAccent : Theme.accent)
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 19
                        text: option.modelData.icon
                    }
                    Text {
                        color: Appearance.menuInk(mouse.containsMouse && option.usable, !option.usable ? Theme.muted : mouse.containsMouse ? Theme.onAccent : Theme.text)
                        font.family: Appearance.uiFont
                        font.pixelSize: 12
                        text: option.modelData.label
                    }
                }
                MouseArea {
                    id: mouse

                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    enabled: option.usable
                    hoverEnabled: true

                    onClicked: {
                        if (!menu.app)
                            return;
                        if (option.modelData.action === "launcher")
                            menu.launcherState.togglePin(menu.app);
                        else if (option.modelData.action === "recent")
                            menu.dockState.toggleRecentExclusion(menu.app.id);
                        else if (menu.inDock)
                            menu.dockState.unpin(menu.app.id);
                        else
                            menu.dockState.pin(menu.app.id);
                        menu.visible = false;
                    }
                }
            }
        }
    }
}
