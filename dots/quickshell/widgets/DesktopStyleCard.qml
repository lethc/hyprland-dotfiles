pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"

AbstractButton {
    id: card
    required property string styleId
    required property string title
    required property string subtitle
    property bool selected: false
    readonly property bool bottomStyle: styleId === "bottom" || styleId === "deepin" || styleId === "i3"
    readonly property bool i3Style: styleId === "i3"
    readonly property bool kaliStyle: styleId === "kali"
    function previewColor(role) {
        const value = card.kaliStyle ? Theme.kaliPreview?.[role] : null;
        if (!value) return Theme[role];
        const number = parseInt(value.slice(1), 16);
        return Qt.rgba((number >> 16 & 255) / 255, (number >> 8 & 255) / 255, (number & 255) / 255, 1);
    }
    readonly property bool deepinStyle:styleId === "deepin"
    implicitHeight: width * .57 + 58
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.role: Accessible.RadioButton
    Accessible.name: title
    Accessible.checked: selected
    background: Item {}
    contentItem: Item {
        Rectangle {
            id: preview
            width: parent.width; height: width * .57
            radius: DesktopStyle.i3 ? 0 : 12
            clip: true
            gradient: Gradient {
                GradientStop {position:0;color:Theme.alpha(card.previewColor("blue"),.72)}
                GradientStop {position:1;color:Theme.alpha(card.previewColor("purple"),.62)}
            }
            Rectangle {
                x: parent.width*.48; y: parent.height*.14
                width: parent.width*.66; height: parent.height*.80; radius: width/2
                rotation: -22; color: Theme.alpha(card.previewColor("accent"),.24)
            }
            Rectangle {
                x: preview.width*.14; y: preview.height*.22
                width: preview.width*.48; height: preview.height*.55
                radius: card.kaliStyle ? 3 : card.deepinStyle ? 7 : card.bottomStyle ? 3 : 7
                color: card.previewColor("surface")
                Rectangle {visible:card.deepinStyle;x:0;y:0;width:parent.width*.22;height:parent.height;color:Theme.alpha(card.previewColor("accent"),.14);radius:DesktopStyle.i3 ? 0 : 6}
                Rectangle {x:8;y:8;width:parent.width*.32;height:4;radius:DesktopStyle.i3 ? 0 : 2;color:card.previewColor("accent")}
                Rectangle {x:8;y:20;width:parent.width-16;height:parent.height-28;radius:DesktopStyle.i3 ? 0 : 3;color:Theme.alpha(card.previewColor("text"),.06)}
            }
            Rectangle {
                x: preview.width*.44; y: preview.height*.32
                width: preview.width*.39; height: preview.height*.48
                radius: card.kaliStyle ? 3 : card.deepinStyle ? 7 : card.bottomStyle ? 3 : 7
                color: card.previewColor("surfaceAlt")
                Rectangle {x:8;y:8;width:parent.width*.34;height:4;radius:DesktopStyle.i3 ? 0 : 2;color:card.previewColor("accent")}
                Column {
                    id: previewLines
                    x:8;y:22;width:parent.width-16;spacing:5
                    Repeater {model:3;Rectangle {required property int index;width:(previewLines?.width || 0)*(index===2?.6:1);height:3;radius:DesktopStyle.i3 ? 0 : 1;color:Theme.alpha(card.previewColor("text"),.20)}}
                }
            }
            Rectangle {
                width: parent.width
                height: card.bottomStyle ? 18 : 10
                y: card.bottomStyle ? parent.height-height : 0
                color: Theme.alpha(card.previewColor("background"),.88)
                Row {
                    x:card.deepinStyle?(parent.width-width)/2:6;anchors.verticalCenter:parent.verticalCenter;spacing:4
                    Repeater {model:card.bottomStyle ? 5 : 1;Rectangle {width:card.bottomStyle?8:5;height:width;radius:card.bottomStyle?2:width/2;color:card.previewColor("accent")}}
                }
                Row {
                    anchors {right:parent.right;rightMargin:6;verticalCenter:parent.verticalCenter}
                    spacing:3
                    Repeater {model:3;Rectangle {width:5;height:3;radius:DesktopStyle.i3 ? 0 : 1;color:card.previewColor("muted")}}
                }
            }
            Rectangle {
                visible: !card.bottomStyle
                width: parent.width*.56;height:20;radius:DesktopStyle.i3 ? 0 : 7
                anchors {horizontalCenter:parent.horizontalCenter;bottom:parent.bottom;bottomMargin:5}
                color: Theme.alpha(card.previewColor("background"),.80)
                Row {
                    anchors.centerIn:parent;spacing:5
                    Repeater {model:5;Rectangle {required property int index;width:12;height:12;radius:DesktopStyle.i3 ? 0 : 4;color:index%2?card.previewColor("accent"):card.previewColor("blue")}}
                }
            }
        }
        // i3: workspace tabs on top and a black i3bar, in i3's stock colours.
        Item {
            visible: card.i3Style
            width: preview.width; height: preview.height
            clip: true
            Rectangle {width:parent.width;height:parent.height;radius:DesktopStyle.i3 ? 0 : 12;color:"#1c1c1c"}
            Row {
                y: 0; width: parent.width; height: 12
                Rectangle {width:parent.width/2;height:12;color:"#285577";border.color:"#4c7899";border.width:1
                    Rectangle {x:5;y:5;width:parent.width*.5;height:2;color:"#ffffff"}}
                Rectangle {width:parent.width/2;height:12;color:"#222222";border.color:"#333333";border.width:1
                    Rectangle {x:5;y:5;width:parent.width*.4;height:2;color:"#888888"}}
            }
            Column {
                x: 10; y: 22; spacing: 6
                Repeater {model:5;Rectangle {required property int index;width:(card.width-20)*(index%2?.42:.62);height:3;color:index===0?"#f0c674":"#555555"}}
            }
            Rectangle {
                y: parent.height-14; width: parent.width; height: 14; color: "#000000"
                Rectangle {x:3;y:2;width:12;height:10;color:"#285577";border.color:"#4c7899";border.width:1}
                Row {
                    anchors {right:parent.right;rightMargin:6;verticalCenter:parent.verticalCenter}
                    spacing: 4
                    Repeater {model:["#00ff00","#ffffff","#ff0000","#ffffff","#ffffff"];Rectangle {required property var modelData;width:10;height:2;color:modelData}}
                }
            }
        }
        Rectangle {
            width:preview.width;height:preview.height;radius:DesktopStyle.i3 ? 0 : 12
            color:"transparent"
            border.width:card.selected || card.activeFocus ? 2 : 1
            border.color:card.selected || card.activeFocus ? Theme.accent : Theme.alpha(Theme.text,card.hovered?.35:.14)
        }
        Rectangle {
            visible:card.selected
            width:24;height:24;radius:DesktopStyle.i3 ? 0 : 12
            x:preview.width-width-8;y:preview.height-height-8
            color:Theme.accent
            Text {anchors.centerIn:parent;text:"✓";color:Appearance.menuAccentInk;font.pixelSize:14;font.bold:true}
        }
        Text {
            y:preview.height+9;width:parent.width
            text:card.title;elide:Text.ElideRight
            color:Theme.text;font.family:Appearance.uiFont;font.pixelSize:13;font.bold:card.selected
        }
        Text {
            y:preview.height+29;width:parent.width
            text:card.subtitle;elide:Text.ElideRight
            color:Theme.muted;font.family:Appearance.uiFont;font.pixelSize:11
        }
    }
}
