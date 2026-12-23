pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"

// One theme of the Skyline bar, with a piece of the bar drawn in it.
AbstractButton {
    id: card

    required property string themeId
    required property string title
    required property string subtitle
    property bool selected: false
    readonly property bool islands: themeId !== "glass"
    readonly property bool mix: themeId === "mix"

    implicitHeight: 118
    opacity: enabled ? 1 : .5
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.role: Accessible.RadioButton
    Accessible.name: title
    Accessible.checked: selected
    background: Item {}

    component Glyph: Text {
        height: parent.height
        verticalAlignment: Text.AlignVCenter
        color: Theme.text
        font.family: "Material Symbols Rounded"
        font.pixelSize: 12
    }
    component Glass: Rectangle {
        height: 20
        radius: 10
        color: Theme.alpha(Theme.background, .62)
        border.width: 1
        border.color: Theme.alpha(Theme.text, .22)
    }
    component Plan: Rectangle {
        id: plan
        property bool current: false
        width: 34
        height: card.islands ? 16 : 20
        anchors.verticalCenter: parent.verticalCenter
        radius: card.islands ? 5 : 10
        color: card.islands ? (current ? Theme.alpha(Theme.text, .14) : "transparent") : current ? Theme.alpha(Theme.accent, .30) : Theme.alpha(Theme.background, .62)
        border.width: card.islands ? 0 : 1
        border.color: current ? Theme.alpha(Theme.accent, .5) : Theme.alpha(Theme.text, .22)
        Row {
            anchors.centerIn: parent
            spacing: 1
            Repeater {
                model: plan.current ? [15, 9] : [20]
                Rectangle {
                    required property int modelData
                    required property int index
                    width: modelData
                    height: 11
                    radius: 3
                    // The ends are as round as the capsule of the glass.
                    readonly property real end: card.islands ? 3 : height / 2
                    topLeftRadius: index === 0 ? end : 3
                    bottomLeftRadius: topLeftRadius
                    topRightRadius: index === (plan.current ? 1 : 0) ? end : 3
                    bottomRightRadius: topRightRadius
                    color: plan.current && index === 0 ? Theme.accent : Theme.alpha(Theme.text, .42)
                }
            }
        }
    }

    contentItem: Item {
        Rectangle {
            id: preview
            width: parent.width
            height: 72
            radius: DesktopStyle.i3 ? 0 : 12
            clip: true
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Theme.alpha(Theme.green, .45) }
                GradientStop { position: 1; color: Theme.alpha(Theme.accent, .45) }
            }
            border.width: card.selected || card.visualFocus ? 2 : 1
            border.color: card.selected || card.visualFocus ? Theme.accent : Theme.alpha(Theme.text, card.hovered ? .35 : .14)

            Glass {
                visible: card.islands
                x: 10
                y: 26
                width: plans.width + 8
            }
            Row {
                id: plans
                x: card.islands ? 14 : 10
                y: 26
                height: 20
                spacing: 4
                Plan { current: true }
                Plan { visible: preview.width >= 200 }
            }
            // Glass: a tile each, the first one half full.
            Row {
                visible: !card.islands
                anchors.right: parent.right
                anchors.rightMargin: 10
                y: 26
                spacing: 4
                Glass {
                    width: 32
                    Rectangle { x: 1; y: 1; width: 18; height: 18; radius: 9; color: Theme.alpha(Theme.text, .20) }
                    Glyph { anchors.horizontalCenter: parent.horizontalCenter; text: "memory" }
                }
                Glass {
                    width: 20
                    color: Theme.alpha(Theme.accent, .30)
                    border.color: Theme.alpha(Theme.accent, .5)
                    Glyph { anchors.horizontalCenter: parent.horizontalCenter; text: "wifi"; color: Theme.accent }
                }
                Glass {
                    width: 20
                    Glyph { anchors.horizontalCenter: parent.horizontalCenter; text: "tune" }
                }
            }
            Row {
                visible: card.islands
                anchors.right: parent.right
                anchors.rightMargin: 10
                y: 26
                spacing: 5
                Glass {
                    width: system.width + 16
                    Row {
                        id: system
                        anchors.horizontalCenter: parent.horizontalCenter
                        height: parent.height
                        spacing: card.mix ? 2 : 6
                        Repeater {
                            model: card.mix ? [.6, .9, .2] : [.6, .9]
                            Item {
                                required property real modelData
                                required property int index
                                width: card.mix ? 7 : 13
                                height: 20
                                Glyph { visible: !card.mix; text: ["memory", "storage", "speed"][parent.index]; height: 18 }
                                Rectangle { visible: !card.mix; y: 16; width: 12; height: 1; color: Theme.alpha(Theme.text, .25) }
                                Rectangle { visible: !card.mix; y: 16; width: 12 * parent.modelData; height: 1; color: Theme.text }
                                Rectangle { visible: card.mix; y: 4; width: 7; height: 12; radius: 2; color: Theme.alpha(Theme.text, .18) }
                                Rectangle { visible: card.mix; y: 16 - height; width: 7; height: Math.round(12 * parent.modelData); radius: 2; color: Theme.alpha(Theme.text, .8) }
                            }
                        }
                    }
                }
                Glass {
                    width: controls.width + 14
                    Row {
                        id: controls
                        anchors.horizontalCenter: parent.horizontalCenter
                        height: parent.height
                        spacing: 5
                        Glyph { text: "wifi" }
                        Glyph { text: "tune" }
                    }
                }
            }
            Rectangle {
                visible: card.selected
                width: 18
                height: 18
                radius: DesktopStyle.i3 ? 0 : 9
                x: preview.width - width - 6
                y: preview.height - height - 5
                color: Theme.accent
                Text { anchors.centerIn: parent; text: "✓"; color: Appearance.menuAccentInk; font.pixelSize: 11; font.bold: true }
            }
        }
        Text {
            y: preview.height + 8
            width: parent.width
            text: card.title
            elide: Text.ElideRight
            color: Theme.text
            font.family: Appearance.uiFont
            font.pixelSize: 13
            font.bold: card.selected
        }
        Text {
            y: preview.height + 27
            width: parent.width
            text: card.subtitle
            elide: Text.ElideRight
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 11
        }
    }
}
