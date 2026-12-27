pragma ComponentBehavior: Bound
import QtQuick
import "../../../services/English.js" as Logic

// The chosen style of the vocabulary widget. Used by the desktop and by the
// samples in Settings. `english` is an EnglishState or something like it.
Item {
    id: view
    property string look: Logic.STYLES[0]
    property var english: null
    property real unit: 1
    implicitWidth: loader.width
    implicitHeight: loader.height
    // The language is to be changed; the menu goes under `item`.
    signal choosing(var item)
    function tap(x, y) {
        if (loader.item?.tap)
            loader.item.tap(x, y);
    }
    Loader {
        id: loader
        sourceComponent: ({compact: compact, list: list})[view.look] || card
    }
    Component { id: card; EnglishCard { english: view.english; unit: view.unit; onChoosing: item => view.choosing(item) } }
    Component { id: compact; EnglishCompact { english: view.english; unit: view.unit; onChoosing: item => view.choosing(item) } }
    Component { id: list; EnglishList { english: view.english; unit: view.unit; onChoosing: item => view.choosing(item) } }
}
