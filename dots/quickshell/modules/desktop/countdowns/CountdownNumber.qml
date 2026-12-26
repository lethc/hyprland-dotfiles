import QtQuick
import QtQuick.Effects
import "../../../core"
import "../../../services/Countdowns.js" as Countdowns

// The nearest countdown written on the wallpaper, without a card. White with a
// dark halo, like the icon names, because the wallpaper can be any colour.
Item {
    id: plain
    property var items: []
    property int current: 0
    property real unit: 1
    // In Settings it is drawn over a card, with the theme's ink.
    property bool overWallpaper: true
    readonly property var item: items[current] || null
    readonly property var next: items.slice(current + 1, current + 3)
    readonly property color ink: overWallpaper ? "#ffffff" : Theme.text
    width: Math.ceil(number.width + words.width + 30 * unit)
    height: Math.round(118 * unit)

    layer.enabled: overWallpaper
    layer.effect: MultiEffect {
        shadowEnabled: true
        shadowColor: "#000000"
        shadowOpacity: .75
        shadowBlur: .45
        shadowVerticalOffset: 1
        shadowHorizontalOffset: 0
    }

    CountdownLabel {
        id: number
        objectName: "countdown-number"
        x: 6 * plain.unit
        anchors.verticalCenter: parent.verticalCenter
        text: Countdowns.count(plain.item, Language)
        color: plain.ink
        font.pixelSize: (plain.item?.days === 0 ? 72 : 104) * plain.unit
        font.weight: Font.Medium
    }
    Column {
        id: words
        anchors.left: number.right
        anchors.leftMargin: 18 * plain.unit
        anchors.verticalCenter: parent.verticalCenter
        CountdownLabel {
            width: Math.min(implicitWidth, 340 * plain.unit)
            text: {
                const item = plain.item;
                if (!item) return "";
                if (item.days === 0) return item.name;
                const word = Countdowns.dayWord(item, Language);
                return item.days > 0 ? Language.tr(word + " para " + item.name, word + " to " + item.name)
                    : Language.tr(word + " desde " + item.name, word + " since " + item.name);
            }
            color: plain.ink
            font.pixelSize: 24 * plain.unit
            font.weight: Font.Medium
        }
        CountdownLabel {
            width: Math.min(implicitWidth, 340 * plain.unit)
            text: plain.item ? Countdowns.dayText(plain.item, Language, true) : ""
            color: Qt.alpha(plain.ink, .88)
            font.pixelSize: 14 * plain.unit
            font.weight: Font.Medium
        }
        CountdownLabel {
            visible: plain.next.length > 0
            topPadding: 8 * plain.unit
            width: Math.min(implicitWidth, 340 * plain.unit)
            text: Language.tr("Después: ", "Next: ") + plain.next.map(item => item.name + ", " + Countdowns.remaining(item, Language)).join(" · ")
            color: Qt.alpha(plain.ink, .88)
            font.pixelSize: 12 * plain.unit
            font.weight: Font.Medium
        }
    }
}
