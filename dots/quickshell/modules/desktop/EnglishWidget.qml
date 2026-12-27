import QtQuick
import "english"

// Words and phrasal verbs from the user's own notes.
DesktopWidget {
    id: widget

    widgetId: "english"
    readonly property var english: board.store.english
    ready: !!english && (english.look === "card" && !english.alone ? english.review?.counts?.total > 0
        : english.words.length > 0 && (english.look === "list" ? english.daily.length > 0 : !!english.word || english.face === "done"))
    width: view.implicitWidth
    height: view.implicitHeight
    opens: () => english.openFile()
    onTurned: steps => english.turn(steps)
    onTapped: (x, y) => view.tap(x, y)

    EnglishView {
        id: view
        objectName: "english-view"
        look: widget.english?.look ?? ""
        english: widget.english
        unit: widget.unit
        onChoosing: item => {
            const p = item.mapToItem(widget.board, 0, item.height + 2 * widget.unit);
            widget.board.menuRequested("english-lists", p.x, p.y);
        }
    }
}
