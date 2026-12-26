import QtQuick
import "../../../core"
import "../../../services/Countdowns.js" as Countdowns

Text {
    property var item: null
    text: Countdowns.icon(item)
    color: Countdowns.ink(item, Appearance.light, Theme.accent)
    font.family: "Material Symbols Rounded"
}
