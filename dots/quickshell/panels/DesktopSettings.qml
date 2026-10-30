pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick
import "../core"
import "../widgets"

PanelWindow {
    id: settings
    required property var barWindow
    signal colorsRequested()
    signal controlsRequested()
    screen: barWindow.screen
    visible: false
    color: "transparent"
    anchors {top:true;bottom:true;left:true;right:true}
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-desktop-settings"
    WlrLayershell.keyboardFocus: visible ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    Item {
        anchors.fill: parent
        focus: true
        Keys.onEscapePressed: settings.visible=false
        MouseArea {anchors.fill:parent;onClicked:settings.visible=false}
        GlassSurface {
            width: Math.min(520,settings.width-40)
            height: Math.min(350,settings.height-48)
            anchors.centerIn: parent
            MouseArea {anchors.fill:parent}
            Column {
                x:24;y:22;width:parent.width-48;spacing:16
                Text {text:Language.tr("Ajustes del escritorio", "Desktop settings");color:Theme.text;font.family:"Google Sans Flex";font.pixelSize:21;font.bold:true}
                Text {text:Language.tr("Estilo global", "Desktop style");color:Theme.text;font.family:"Google Sans Flex";font.pixelSize:14}
                Row {
                    width:parent.width;spacing:8
                    DesktopButton {
                        width:(parent.width-8)/2;height:48
                        text:Language.tr("Actual · barra superior", "Current · top bar")
                        primary:AppearanceSettings.desktopStyle==="current"
                        enabled:AppearanceSettings.ready
                        onClicked:AppearanceSettings.setDesktopStyle("current")
                    }
                    DesktopButton {
                        width:(parent.width-8)/2;height:48
                        text:Language.tr("Nuevo · barra inferior", "New · bottom bar")
                        primary:AppearanceSettings.desktopStyle==="bottom"
                        enabled:AppearanceSettings.ready
                        onClicked:AppearanceSettings.setDesktopStyle("bottom")
                    }
                }
                Text {width:parent.width;text:Language.tr("Los colores y controles se conservan al cambiar de estilo.","Your colours and controls are kept when changing styles.");wrapMode:Text.Wrap;color:Theme.muted;font.family:"Google Sans Flex";font.pixelSize:12}
                DesktopButton {width:parent.width;text:Language.tr("Colores y modo claro/oscuro…", "Colours and light/dark mode…");onClicked:{settings.visible=false;settings.colorsRequested()}}
                DesktopButton {width:parent.width;text:Language.tr("Personalizar controles…", "Customise controls…");onClicked:{settings.visible=false;settings.controlsRequested()}}
                DesktopButton {anchors.right:parent.right;text:Language.tr("Cerrar", "Close");onClicked:settings.visible=false}
            }
        }
    }
}
