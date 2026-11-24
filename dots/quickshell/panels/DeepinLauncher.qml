pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

PanelWindow {
    id: launcher
    required property var barWindow
    required property var state
    required property var desktop
    property bool opened: false
    property int selected: 0
    readonly property var results: state.results(search.text)
    signal universalRequested(string query)
    signal powerRequested
    function launch(app) {
        if (app) {
            opened = false;
            state.launch(app);
        }
    }
    onOpenedChanged: if (opened) {
        search.clear();
        selected = 0;
        Qt.callLater(() => search.forceActiveFocus());
    }
    visible: opened
    screen: barWindow.screen
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-deepin-launcher"
    WlrLayershell.keyboardFocus: opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    MouseArea {
        anchors.fill: parent
        onClicked: launcher.opened = false
    }
    GlassSurface {
        id: body
        width: Math.min(660, launcher.width - 32)
        height: Math.min(520, launcher.height - launcher.barWindow.height - 32)
        x: Math.max(16, (launcher.width - width) / 2)
        y: launcher.height - launcher.barWindow.height - height - 10
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 12)
        focus: true
        MouseArea {
            anchors.fill: parent
        }
        Keys.onEscapePressed: launcher.opened = false
        Keys.onDownPressed: launcher.selected = Math.min(launcher.results.length - 1, launcher.selected + 1)
        Keys.onUpPressed: launcher.selected = Math.max(0, launcher.selected - 1)
        Row {
            x: 8
            y: 14
            width: 40
            height: parent.height - 74
            Column {
                spacing: 12
                Repeater {
                    model: [
                        {
                            icon: "desktop_windows",
                            path: "",name:Language.tr("Carpeta personal", "Home folder")
                        },
                        {
                            icon: "image",
                            path: "Pictures",name:Language.tr("Imágenes", "Pictures")
                        },
                        {
                            icon: "description",
                            path: "Documents",name:Language.tr("Documentos", "Documents")
                        },
                        {
                            icon: "folder",
                            path: "Downloads",name:Language.tr("Descargas", "Downloads")
                        }
                    ]
                    DesktopButton {
                        id: folderButton
                        required property var modelData
                        width: 34
                        height: 34
                        flat: true
                        Accessible.name:modelData.name
                        ControlToolTip{visible:folderButton.hovered;text:folderButton.modelData.name}
                        text: "​"
                        Text {
                            anchors.centerIn: parent
                            text: folderButton.modelData.icon
                            font.family: "Material Symbols Rounded"
                            font.pixelSize: 19
                            color: Theme.text
                        }
                        onClicked: {
                            launcher.opened = false;
                            Language.execDetached(["xdg-open", Quickshell.env("HOME") + (modelData.path ? "/" + modelData.path : "")]);
                        }
                    }
                }
            }
        }
        Rectangle {
            x: 50
            y: 0
            width: 1
            height: parent.height - 50
            color: Appearance.divider
        }
        ListView {
            id: applications
            x: 58
            y: 12
            width: Math.min(188, body.width * .30)
            height: body.height - 72
            clip: true
            spacing: 2
            model: launcher.results
            currentIndex: launcher.selected
            onCurrentIndexChanged: if (currentIndex >= 0)
                positionViewAtIndex(currentIndex, ListView.Contain)
            ScrollBar.vertical: ScrollBar {
                width: 4
            }
            delegate: Rectangle {
                id: row
                required property var modelData
                required property int index
                width: applications.width
                height: 38
                radius: DesktopStyle.i3 ? 0 : 6
                color: row.index === launcher.selected ? Appearance.hover : "transparent"
                Image {
                    x: 7
                    anchors.verticalCenter: parent.verticalCenter
                    width: 24
                    height: 24
                    source: launcher.desktop.appIcon(row.modelData.icon || row.modelData.id)
                    smooth: true
                    mipmap: true
                    fillMode: Image.PreserveAspectFit
                }
                Text {
                    x: 39
                    width: parent.width - 43
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.name
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    color: Theme.text
                    font.family: Appearance.uiFont
                    font.pixelSize: 12
                }
                MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    onEntered: launcher.selected = row.index
                    onClicked: launcher.launch(row.modelData)
                }
            }
        }
        Text {
            x: applications.x + applications.width + 16
            y: 16
            text: search.text ? Language.tr("Resultados", "Results") : Language.tr("Más utilizadas", "Frequently used")
            color: Theme.text
            font.family: Appearance.uiFont
            font.pixelSize: 14
            font.bold: true
        }
        GridView {
            id: favourites
            x: applications.x + applications.width + 12
            y: 48
            width: body.width - x - 12
            height: body.height - y - 64
            clip: true
            cellWidth: width / Math.max(2, Math.floor(width / 84))
            cellHeight: 88
            model: launcher.results.slice(0, search.text ? 48 : 20)
            delegate: Rectangle {
                id: app
                required property var modelData
                width: favourites.cellWidth - 4
                height: 84
                radius: DesktopStyle.i3 ? 0 : 8
                color: pointer.containsMouse ? Appearance.hover : "transparent"
                Image {
                    width: 34
                    height: 34
                    x: (parent.width - width) / 2
                    y: 8
                    source: launcher.desktop.appIcon(app.modelData.icon || app.modelData.id)
                    smooth: true
                    mipmap: true
                    fillMode: Image.PreserveAspectFit
                }
                Text {
                    x: 4
                    y: 50
                    width: parent.width - 8
                    text: app.modelData.name
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    horizontalAlignment: Text.AlignHCenter
                    color: Theme.text
                    font.family: Appearance.uiFont
                    font.pixelSize: 10
                }
                MouseArea {
                    id: pointer
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: launcher.launch(app.modelData)
                }
            }
        }
        Rectangle {
            x: 0
            y: parent.height - 50
            width: parent.width
            height: 1
            color: Appearance.divider
        }
        DesktopButton {
            x: 8
            y: parent.height - 42
            width: 34
            height: 32
            text: "​"
            flat: true
            Text {
                anchors.centerIn: parent
                text: "power_settings_new"
                font.family: "Material Symbols Rounded"
                font.pixelSize: 20
                color: Theme.text
            }
            onClicked: {
                launcher.opened = false;
                launcher.powerRequested();
            }
        }
        TextField {
            id: search
            x: 58
            y: parent.height - 42
            width: parent.width - 112
            height: 32
            placeholderText: Language.tr("Buscar aplicaciones…", "Search applications…")
            color: Theme.text
            placeholderTextColor: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 13
            selectByMouse: true
            background: Rectangle {
                radius: DesktopStyle.i3 ? 0 : 6
                color: Appearance.control
            }
            onTextChanged: launcher.selected = 0
            Keys.onDownPressed: launcher.selected = Math.min(launcher.results.length - 1, launcher.selected + 1)
            Keys.onUpPressed: launcher.selected = Math.max(0, launcher.selected - 1)
            Keys.onEscapePressed: launcher.opened = false
            onAccepted: {
                if (launcher.results.length)
                    launcher.launch(launcher.results[launcher.selected]);
                else {
                    launcher.opened = false;
                    launcher.universalRequested(text);
                }
            }
        }
        DesktopButton {
            x: parent.width - 46
            y: parent.height - 42
            width: 34
            height: 32
            text: "↗"
            flat: true
            onClicked: {
                launcher.opened = false;
                launcher.universalRequested(search.text);
            }
        }
    }
}
