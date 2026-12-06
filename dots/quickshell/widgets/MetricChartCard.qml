pragma ComponentBehavior: Bound
import QtQuick
import "../core"

// Two minutes of history under a title, shared by the CPU and RAM popups.
Column {
    id: card
    property string title: ""
    property var samples: []
    property string footnote: ""
    spacing: 8
    Row {
        width: parent.width
        Text {
            width: parent.width - 100
            text: card.title
            elide: Text.ElideRight
            color: Theme.text
            font.family: Appearance.uiFont; font.pixelSize: 12; font.bold: true
        }
        Text {
            width: 100; horizontalAlignment: Text.AlignRight
            text: Language.tr("Últimos 2 min", "Last 2 min")
            color: Theme.muted
            font.family: Appearance.uiFont; font.pixelSize: 10
        }
    }
    UsageChart {
        width: parent.width; height: 104
        samples: card.samples
    }
    Text {
        width: parent.width
        visible: text !== ""
        text: card.footnote
        color: Theme.muted
        font.family: Appearance.uiFont; font.pixelSize: 10
    }
}
