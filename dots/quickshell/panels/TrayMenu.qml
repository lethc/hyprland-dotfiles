pragma ComponentBehavior: Bound
import Quickshell
import QtQuick
import "../core"
import "../widgets"

// QML menus use the same live palette as the bar instead of a cached native
// QApplication palette. QsMenuOpener retains the app's dynamic D-Bus actions.
AnimatedPopup {
    id: popup

    required property var barWindow
    readonly property var current: stack.length ? stack[stack.length - 1] : null
    readonly property var entries: current?.opener.children.values || []
    property real positionX: 0
    property var stack: []
    property var target: null

    function clearStack() {
        const previous = stack;
        stack = [];
        for (const level of previous)
            level.opener.destroy();
    }
    function open(item, x) {
        target = item;
        positionX = x;
        clearStack();
        pushMenu(item.menu, item.title || Language.t("Aplicación"));
        visible = true;
    }
    function popMenu() {
        if (stack.length < 2)
            return;
        const previous = stack[stack.length - 1];
        stack = stack.slice(0, -1);
        previous.opener.destroy();
    }
    function pushMenu(menu, title) {
        // Retain each parent's opener while browsing a nested menu. Some apps
        // populate children only while that parent is subscribed/open.
        const opener = openerComponent.createObject(popup, {
            menu: menu
        });
        stack = stack.concat([
            {
                opener: opener,
                title: title
            }
        ]);
    }

    anchor.rect.x: Math.max(8, Math.min(positionX, barWindow.width - implicitWidth - 8))
    anchor.rect.y: DesktopStyle.popupY(barWindow.height, implicitHeight, 6)
    anchor.window: barWindow
    color: "transparent"
    implicitHeight: Math.min(content.implicitHeight + 12, Math.max(160, barWindow.screen.height - barWindow.height - 30))
    implicitWidth: 252
    visible: false

    onVisibleChanged: if (!visible) {
        clearStack();
        target = null;
    }

    Connections {
        function onHasMenuChanged() {
            if (!popup.target?.hasMenu)
                popup.visible = false;
        }

        target: popup.target
    }
    Component {
        id: openerComponent

        QsMenuOpener {
        }
    }
    MenuSurface {
        BarReveal { shown: popup.visible }
        anchors.fill: parent
        border.color: Appearance.hairline
        color: Appearance.panel
        legacyRadius: 12

        Flickable {
            anchors.fill: parent
            anchors.margins: 6
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            contentHeight: content.implicitHeight

            Column {
                id: content

                spacing: 2
                width: parent.width

                Rectangle {
                    visible: !DesktopStyle.deepin || popup.stack.length > 1
                    color: Appearance.menuFill(popup.stack.length > 1 && backMouse.containsMouse, popup.stack.length > 1 && backMouse.containsMouse ? Appearance.hover : "transparent")
                    height: visible ? 24 : 0
                    radius: DesktopStyle.i3 ? 0 : 4
                    width: content.width

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 8
                        x: 10

                        Text {
                            color: Appearance.menuInk(backMouse.containsMouse, backMouse.containsMouse ? Theme.selectionInk : Theme.accent)
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 15
                            text: "arrow_back"
                            visible: popup.stack.length > 1
                        }
                        Text {
                            color: Appearance.menuInk(popup.stack.length > 1 && backMouse.containsMouse, popup.stack.length > 1 && backMouse.containsMouse ? Theme.text : Theme.muted)
                            elide: Text.ElideRight
                            font.family: Appearance.uiFont
                            font.pixelSize: 12
                            text: popup.current?.title || Language.t("Aplicación")
                            width: content.width - 48
                        }
                    }
                    MouseArea {
                        id: backMouse

                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        enabled: popup.stack.length > 1
                        hoverEnabled: true

                        onClicked: popup.popMenu()
                    }
                }
                Repeater {
                    model: popup.entries

                    Rectangle {
                        id: entry

                        required property var modelData

                        color: !modelData.isSeparator && modelData.enabled && mouse.containsMouse ? Theme.accent : "transparent"
                        height: modelData.isSeparator ? 7 : 24
                        radius: DesktopStyle.i3 ? 0 : 4
                        width: content.width

                        Rectangle {
                            color: Appearance.divider
                            height: 1
                            visible: entry.modelData.isSeparator
                            width: parent.width - 16
                            x: 8
                            y: 4
                        }
                        Row {
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 8
                            visible: !entry.modelData.isSeparator
                            x: 8

                            Item {
                                height: 16
                                width: 16

                                AppIcon {
                                    anchors.fill: parent
                                    iconSource: entry.modelData.icon
                                    visible: !!entry.modelData.icon
                                }
                                Text {
                                    anchors.centerIn: parent
                                    color: Appearance.menuInk(mouse.containsMouse, mouse.containsMouse ? Theme.onAccent : Theme.accent)
                                    font.family: "Material Symbols Rounded"
                                    font.pixelSize: 15
                                    text: entry.modelData.checkState === Qt.Checked ? "check" : ""
                                    visible: entry.modelData.buttonType !== QsMenuButtonType.None
                                }
                            }
                            Text {
                                color: Appearance.menuInk(entry.modelData.enabled && mouse.containsMouse, !entry.modelData.enabled ? Theme.muted : mouse.containsMouse ? Theme.onAccent : Theme.text)
                                elide: Text.ElideRight
                                font.family: Appearance.uiFont
                                font.pixelSize: 12
                                text: entry.modelData.text.replace(/&&/g, "\u0000").replace(/&/g, "").replace(/\u0000/g, "&")
                                width: content.width - 64
                            }
                            Text {
                                color: Appearance.menuInk(mouse.containsMouse, mouse.containsMouse ? Theme.onAccent : Theme.accent)
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 15
                                text: "chevron_right"
                                visible: entry.modelData.hasChildren
                            }
                        }
                        MouseArea {
                            id: mouse

                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            enabled: !entry.modelData.isSeparator && entry.modelData.enabled
                            hoverEnabled: true

                            onClicked: {
                                if (entry.modelData.hasChildren)
                                    popup.pushMenu(entry.modelData, entry.modelData.text.replace(/&/g, ""));
                                else {
                                    entry.modelData.triggered();
                                    popup.visible = false;
                                }
                            }
                        }
                    }
                }
                Text {
                    color: Theme.muted
                    font.family: Appearance.uiFont
                    font.pixelSize: 12
                    padding: 10
                    text: Language.t("Cargando menú…")
                    visible: popup.entries.length === 0
                    width: content.width
                }
            }
        }
    }
}
