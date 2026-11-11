pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

Item {
    id: page
    property bool controlsActive:false
    property bool desktopActive:false
    property bool barActive:false
    // BarDefaultsReport.report() groups for the top bar page.
    property var barReport:[]
    // DesktopFilesState; null hides nothing but disables the switch.
    property var desktopFiles:null
    readonly property string activePage: controlsActive?"controls":desktopActive?"desktop":barActive?"bar":"personalization"
    property alias contentItem:body
    signal personalizationRequested()
    signal desktopRequested()
    signal barRequested()
    signal barEditRequested(var edit, var value)
    signal moveRequested()
    signal closeRequested()
    signal colorsRequested()
    signal controlsRequested()
    readonly property int sidebarWidth: width < 740 ? 166 : 204
    readonly property var styles: [
        {id:"current",title:Language.tr("Escritorio actual", "Current desktop"),subtitle:Language.tr("Barra superior y dock", "Top bar and dock")},
        {id:"bottom",title:Language.tr("Escritorio inferior", "Bottom desktop"),subtitle:Language.tr("Barra de tareas inferior", "Bottom taskbar")},
        {id:"deepin",title:"Deepin / UOS",subtitle:Language.tr("Aplicaciones centradas y paneles Deepin", "Centred applications and Deepin panels")},
        {id:"kali",title:"Kali Linux",subtitle:Language.tr("Barra compacta y colores originales de Kali", "Compact panel and original Kali colours")}
    ]
    function matches(text) {return text.toLowerCase().includes(search.text.trim().toLowerCase());}
    readonly property var filteredStyles: styles.filter(style=>matches(style.title+" "+style.subtitle))
    Rectangle {
        width:page.sidebarWidth;height:parent.height
        radius:16
        color:Theme.alpha(Theme.accent,DesktopStyle.deepin?(Appearance.light?.13:.08):(Appearance.light?.09:.07))
        Rectangle {anchors.right:parent.right;width:16;height:parent.height;color:parent.color}
        MouseArea {
            objectName:"desktop-settings-sidebar-titlebar"
            width:parent.width;height:64
            cursorShape:pressed?Qt.ClosedHandCursor:Qt.OpenHandCursor
            onPressed:page.moveRequested()
        }
        Text {x:22;y:24;text:"settings";font.family:"Material Symbols Rounded";font.pixelSize:30;color:Theme.text}
        Text {x:62;y:30;text:Language.tr("Ajustes", "Settings");font.family:"Google Sans Flex";font.pixelSize:17;font.bold:true;color:Theme.text}
        TextField {
            id:search;objectName:"personalization-search"
            x:14;y:76;width:parent.width-28;height:34
            placeholderText:Language.tr("Buscar", "Search")
            color:Theme.text;placeholderTextColor:Theme.muted
            font.family:"Google Sans Flex";font.pixelSize:12
            leftPadding:12;rightPadding:12;selectByMouse:true
            background:Rectangle {radius:8;color:Theme.alpha(Theme.background,.65);border.width:search.activeFocus?1:0;border.color:Theme.accent}
        }
        Column {
            x:12;y:132;width:parent.width-24;spacing:7
            Repeater {
                model:[
                    {id:"personalization",icon:"palette",title:Language.tr("Personalización", "Personalisation")},
                    {id:"desktop",icon:"desktop_windows",title:Language.tr("Escritorio", "Desktop")},
                    {id:"bar",icon:"toolbar",title:Language.tr("Barra superior", "Top bar")},
                    {id:"colors",icon:"contrast",title:Language.tr("Colores", "Colours")},
                    {id:"controls",icon:"tune",title:Language.tr("Controles", "Controls")}
                ]
                AbstractButton {
                    id:nav;required property var modelData
                    width:parent.width;height:42
                    objectName:"desktop-nav-"+modelData.id
                    Accessible.name:modelData.title
                    onClicked: {
                        if (modelData.id==="colors")page.colorsRequested();
                        else if (modelData.id==="controls")page.controlsRequested();
                        else if (modelData.id==="desktop")page.desktopRequested();
                        else if (modelData.id==="bar")page.barRequested();
                        else {search.clear();page.personalizationRequested();}
                    }
                    background:Rectangle {radius:9;color:nav.modelData.id===page.activePage?Theme.accent:nav.hovered?Appearance.hover:"transparent"}
                    contentItem:Item {
                        Text {x:10;anchors.verticalCenter:parent.verticalCenter;text:nav.modelData.icon;color:nav.modelData.id===page.activePage?Appearance.menuAccentInk:Theme.muted;font.family:"Material Symbols Rounded";font.pixelSize:21}
                        Text {x:40;width:parent.width-44;anchors.verticalCenter:parent.verticalCenter;text:nav.modelData.title;elide:Text.ElideRight;color:nav.modelData.id===page.activePage?Appearance.menuAccentInk:Theme.text;font.family:"Google Sans Flex";font.pixelSize:12}
                    }
                }
            }
        }
    }
    Rectangle {x:sidebarWidth-1;width:1;height:parent.height;color:Appearance.divider}
    Item {
        id:body
        objectName:"desktop-settings-content"
        x:page.sidebarWidth;y:0;width:page.width-x;height:parent.height
        MouseArea {
            visible:!page.controlsActive
            objectName:"desktop-settings-titlebar"
            x:0;y:0;width:parent.width-58;height:64
            cursorShape:pressed?Qt.ClosedHandCursor:Qt.OpenHandCursor
            onPressed:page.moveRequested()
        }
        Text {visible:!page.controlsActive;x:28;y:27;text:page.desktopActive?Language.tr("Escritorio", "Desktop"):page.barActive?Language.tr("Barra superior", "Top bar"):Language.tr("Personalización", "Personalisation");color:Theme.accent;font.family:"Google Sans Flex";font.pixelSize:16}
        DesktopButton {visible:!page.controlsActive;objectName:"desktop-settings-close";x:parent.width-width-18;y:18;width:32;height:30;text:"×";flat:true;onClicked:page.closeRequested();Accessible.name:Language.tr("Cerrar", "Close")}
        Rectangle {
            id:desktopCard
            visible:page.activePage==="desktop"
            objectName:"desktop-page"
            x:26;y:76;width:parent.width-52;height:76;radius:12
            color:Theme.alpha(Theme.surface,Appearance.light?.85:.70)
            Text {x:16;anchors.verticalCenter:parent.verticalCenter;text:"desktop_windows";font.family:"Material Symbols Rounded";font.pixelSize:24;color:Theme.accent}
            Column {
                x:54;anchors.verticalCenter:parent.verticalCenter;width:parent.width-x-74;spacing:4
                Text {width:parent.width;text:Language.tr("Widget de escritorio", "Desktop widget");elide:Text.ElideRight;color:Theme.text;font.family:"Google Sans Flex";font.pixelSize:13}
                Text {width:parent.width;wrapMode:Text.WordWrap;text:Language.tr("Iconos de la carpeta Escritorio y menú contextual sobre el fondo de pantalla", "Desktop folder icons and the right-click menu over the wallpaper");color:Theme.muted;font.family:"Google Sans Flex";font.pixelSize:11}
            }
            DesktopSwitch {
                objectName:"desktop-enabled-switch"
                anchors.right:parent.right;anchors.rightMargin:18;anchors.verticalCenter:parent.verticalCenter
                enabled:!!page.desktopFiles && page.desktopFiles.preferencesReady
                checked:!page.desktopFiles || page.desktopFiles.enabled
                onToggled:if (page.desktopFiles) page.desktopFiles.setEnabled(checked)
                Accessible.name:Language.tr("Widget de escritorio", "Desktop widget")
            }
        }
        BarDefaultsPage {
            objectName:"bar-defaults-page"
            visible:page.activePage==="bar"
            x:26;y:76;width:parent.width-52;height:parent.height-y-24
            groups:page.barReport
            onEditRequested:(edit,value)=>page.barEditRequested(edit,value)
        }
        ScrollView {
            visible:page.activePage==="personalization"
            id:scroll;objectName:"personalization-scroll";x:26;y:76;width:parent.width-52;height:parent.height-y-24
            clip:true
            contentWidth:availableWidth
            ScrollBar.horizontal.policy:ScrollBar.AlwaysOff
            Column {
                width:scroll.availableWidth;spacing:12
                Rectangle {
                    width:parent.width;height:themeContent.implicitHeight+36;radius:12
                    color:Theme.alpha(Theme.surface,Appearance.light?.85:.70)
                    Column {
                        id:themeContent;x:18;y:18;width:parent.width-36;spacing:16
                        Text {text:Language.tr("Tema del escritorio", "Desktop theme");color:Theme.text;font.family:"Google Sans Flex";font.pixelSize:15;font.bold:true}
                        Flow {
                            width:parent.width;height:childrenRect.height;spacing:16
                            Repeater {
                                model:page.filteredStyles
                                DesktopStyleCard {
                                    required property var modelData
                                    objectName:"desktop-style-"+modelData.id
                                    width:parent.width>=420?(parent.width-16)/2:parent.width
                                    styleId:modelData.id;title:modelData.title;subtitle:modelData.subtitle
                                    selected:AppearanceSettings.desktopStyle===modelData.id
                                    enabled:AppearanceSettings.ready && !Theme.busy
                                    onClicked:AppearanceSettings.setDesktopStyle(modelData.id)
                                }
                            }
                        }
                        Column {
                            visible:AppearanceSettings.desktopStyle === "kali"
                            width:parent.width
                            spacing:8
                            Text {text:Language.tr("Colores de Kali", "Kali colours");color:Theme.text;font.family:"Google Sans Flex";font.pixelSize:13}
                            Flow {
                                width:parent.width;spacing:8
                                Repeater {
                                    model:[{id:"original",label:Language.tr("Originales de Kali", "Kali originals")},{id:"shared",label:Language.tr("Paleta compartida", "Shared palette")}]
                                    DesktopButton {
                                        required property var modelData
                                        objectName:"desktop-palette-"+modelData.id
                                        text:(AppearanceSettings.desktopPaletteMode===modelData.id?"✓  ":"")+modelData.label
                                        enabled:AppearanceSettings.ready && !Theme.busy
                                        onClicked:AppearanceSettings.setDesktopPaletteMode(modelData.id)
                                    }
                                }
                            }
                            Text {width:parent.width;wrapMode:Text.WordWrap;text:Language.tr("Claro u oscuro se elige en Apariencia y colores.", "Choose light or dark in Appearance and colours.");color:Theme.muted;font.family:"Google Sans Flex";font.pixelSize:11}
                        }
                        Text {visible:Theme.error.length>0;width:parent.width;wrapMode:Text.WordWrap;text:Theme.error;color:Theme.red;font.family:"Google Sans Flex";font.pixelSize:11}
                        Text {visible:page.filteredStyles.length===0;text:Language.tr("Sin coincidencias", "No matches");color:Theme.muted;font.family:"Google Sans Flex";font.pixelSize:12}
                    }
                }
                Repeater {
                    model:[
                        {id:"appearance",icon:"contrast",title:Language.tr("Apariencia y colores", "Appearance and colours"),detail:Theme.displayName,value:Theme.automatic?Language.tr("Automático", "Automatic"):Theme.mode==="light"?Language.tr("Claro", "Light"):Language.tr("Oscuro", "Dark")},
                        {id:"controls",icon:"dashboard_customize",title:Language.tr("Barra y controles", "Taskbar and controls"),detail:Language.tr("Organización, tamaños y controles disponibles", "Arrangement, sizes and available controls"),value:""}
                    ]
                    AbstractButton {
                        id:option;required property var modelData
                        objectName:"personalization-"+modelData.id
                        width:parent.width;height:visible?66:0
                        visible:page.matches(modelData.title+" "+modelData.detail)
                        onClicked:modelData.id==="appearance"?page.colorsRequested():page.controlsRequested()
                        Accessible.name:modelData.title
                        background:Rectangle {radius:12;color:option.hovered?Appearance.hover:Theme.alpha(Theme.surface,Appearance.light?.85:.70)}
                        contentItem:Item {
                            Text {x:14;anchors.verticalCenter:parent.verticalCenter;text:option.modelData.icon;font.family:"Material Symbols Rounded";font.pixelSize:24;color:Theme.accent}
                            Column {
                                x:50;anchors.verticalCenter:parent.verticalCenter;width:parent.width-146;spacing:4
                                Text {width:parent.width;text:option.modelData.title;elide:Text.ElideRight;color:Theme.text;font.family:"Google Sans Flex";font.pixelSize:13}
                                Text {width:parent.width;text:option.modelData.detail;elide:Text.ElideRight;color:Theme.muted;font.family:"Google Sans Flex";font.pixelSize:11}
                            }
                            Text {anchors {right:parent.right;rightMargin:38;verticalCenter:parent.verticalCenter}text:option.modelData.value;color:Theme.muted;font.family:"Google Sans Flex";font.pixelSize:12}
                            Text {anchors {right:parent.right;rightMargin:16;verticalCenter:parent.verticalCenter}text:"›";color:Theme.muted;font.pixelSize:22}
                        }
                    }
                }
            }
        }
    }
}
