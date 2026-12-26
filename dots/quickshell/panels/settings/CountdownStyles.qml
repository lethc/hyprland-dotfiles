pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../../core"
import "../../modules/desktop/countdowns"
import "../../services/Countdowns.js" as Countdowns

// The countdown widget's styles, each drawn small with the user's own
// countdowns (or two examples while there are none).
Item {
    id: row
    property var desktopFiles: null
    readonly property var samples: {
        const real = desktopFiles?.visibleCountdowns ?? [];
        return real.length ? real.slice(0, 4) : [
            {id: "a", name: Language.tr("Fin de semana", "Weekend"), color: "#92D0FF", icon: "", date: "2030-01-05", days: 3, progress: .6},
            {id: "b", name: Language.tr("Vacaciones", "Holidays"), color: "#F796A7", icon: "travel", date: "2030-02-01", days: 30, progress: .3}
        ];
    }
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
            model: Countdowns.STYLES
            AbstractButton {
                id: option
                required property string modelData
                readonly property bool chosen: row.desktopFiles?.countdownStyle === modelData
                objectName: "countdown-style-" + modelData
                width: Math.floor((grid.width - (grid.columns - 1) * grid.spacing) / grid.columns)
                height: 132
                text: Countdowns.styleLabel(modelData, Language)
                checked: chosen
                Accessible.name: text
                Accessible.role: Accessible.RadioButton
                onClicked: row.desktopFiles.setCountdownStyle(modelData)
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
                        CountdownView {
                            anchors.centerIn: parent
                            width: implicitWidth
                            height: implicitHeight
                            look: option.modelData
                            items: row.samples
                            overWallpaper: false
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
