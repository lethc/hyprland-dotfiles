pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../../core"
import "../../modules/desktop/english"
import "../../services/English.js" as Logic

// The vocabulary widget's styles, each drawn small.
Item {
    id: row
    property var desktopFiles: null
    // The user's own words, or an example while there are none. The samples
    // stay as they are: nothing they offer does anything.
    readonly property var entries: {
        const own = (desktopFiles?.english?.words ?? []).filter(entry => entry.ipa && entry.parts[1] && entry.example.length < 60);
        return own.length > 2 ? own.slice(0, 3) : Logic.parse("## Words\nwobbly (/ˈwɒb.əl.i/) = tambaleante, e.g. This table is a bit wobbly.\nhint (/hɪnt/) = pista, e.g. Give me a hint.\nswamp (/swɒmp/) = pantano, e.g. Alligators live in that swamp.");
    }
    readonly property var samples: ({word: entries[0], daily: entries, open: 0, revealed: false, face: "read", known: entries, gapable: true,
        review: {counts: {total: 20, seen: 6, learnt: 2, learning: 1, due: 3, new: 2, today: 4}, choices: [], wake: null}})
    width: parent ? parent.width : 0
    height: grid.y + grid.height + 14

    Rectangle {
        x: 14
        width: parent.width - 28
        height: 1
        color: Appearance.divider
    }
    Text {
        x: 16
        y: 14
        text: Language.tr("Estilo", "Style")
        color: Theme.text
        font.family: Appearance.uiFont
        font.pixelSize: 13
    }
    Grid {
        id: grid
        x: 14
        y: 40
        width: parent.width - 28
        spacing: 10
        columns: Math.max(2, Math.min(3, Math.floor(width / 170)))
        Repeater {
            model: Logic.STYLES
            AbstractButton {
                id: option
                required property string modelData
                readonly property bool chosen: row.desktopFiles?.english?.look === modelData
                objectName: "english-style-" + modelData
                width: Math.floor((grid.width - (grid.columns - 1) * grid.spacing) / grid.columns)
                height: 132
                text: Logic.styleLabel(modelData, Language)
                checked: chosen
                Accessible.name: text
                Accessible.role: Accessible.RadioButton
                onClicked: row.desktopFiles.updateWidget("english", {style: modelData})
                background: Rectangle {
                    radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 4 : 10)
                    color: option.down ? Appearance.pressed : option.hovered ? Appearance.hover : Appearance.control
                    border.width: option.chosen || option.visualFocus ? 2 : 1
                    border.color: option.chosen ? Theme.accent : option.visualFocus ? Theme.text : Appearance.hairline
                }
                contentItem: Item {
                    Item {
                        id: stage
                        width: parent.width
                        height: parent.height - 26
                        EnglishView {
                            anchors.centerIn: parent
                            width: implicitWidth
                            height: implicitHeight
                            look: option.modelData
                            english: row.samples
                            enabled: false
                            scale: Math.min(.7, (stage.width - 16) / Math.max(1, width), (stage.height - 14) / Math.max(1, height))
                        }
                    }
                    Text {
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 6
                        width: parent.width
                        horizontalAlignment: Text.AlignHCenter
                        text: option.text
                        elide: Text.ElideRight
                        color: option.chosen ? Theme.accent : Theme.text
                        font.family: Appearance.uiFont
                        font.pixelSize: 12
                    }
                }
            }
        }
    }
}
