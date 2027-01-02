pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "Annotations.js" as Draw
import "Region.js" as Region

// The editor of a capture, in the place where it was taken: what is cut, what is drawn on it and its bars.
Item {
    id: editor
    required property var capture
    required property var output
    // The file with the frozen monitor, and its pixels for each one of the desktop.
    required property string frozen
    required property real screenRatio
    // Pixels of the monitor in one of the desktop: what a grab is measured with.
    required property real scaling
    readonly property var choice: capture.choice
    readonly property string kind: choice?.kind ?? ""
    // A window shown with what was behind it is a piece of the screen.
    readonly property bool real: kind === "window" && capture.background === "real"
    readonly property var screenTiles: [{source: frozen, x: 0, y: 0, width: output.width, height: output.height}]
    readonly property var tiles: choice?.tiles && !real ? choice.tiles : screenTiles
    readonly property real ratio: choice?.tiles && !real ? choice.ratio : screenRatio
    readonly property bool busy: capture.stage === "finishing"

    // How far what is cut can go.
    readonly property var extent: kind === "image" ? choice.box : {width: output.width, height: output.height}
    // What is exported.
    property var crop: choice?.box ?? {x: 0, y: 0, width: 1, height: 1}
    onRealChanged: if (choice?.kind === "window")
        crop = real ? {x: choice.window.x, y: choice.window.y, width: choice.window.width, height: choice.window.height} : choice.box
    // While it is exported in strips, the one being drawn.
    property var strip: null

    property var history: Draw.history()
    readonly property var shapes: history.shapes
    property int selected: -1
    readonly property var selection: shapes[selected] ?? null
    // What the pointer or the keyboard is changing, and its place in the list; -1 when it is new.
    property var draft: null
    property int draftIndex: -1
    readonly property var drawn: !draft ? shapes : draftIndex < 0 ? shapes.concat([draft]) : shapes.map((shape, index) => index === draftIndex ? draft : shape)
    readonly property int draftPlace: !draft ? -1 : draftIndex < 0 ? shapes.length : draftIndex
    readonly property bool writing: draft?.tool === "text" && writer.active
    // The shape with handles: the one being changed, or else the chosen one.
    readonly property var held: draft && (draftIndex >= 0 || draft.tool === "text") ? draft : draft ? null : selection

    property string tool: "select"
    property string colour: capture.options.colour
    property int thickness: capture.options.width
    property string family: capture.options.font
    property int size: capture.options.size
    property bool paletteOpen: false

    // The view: a long capture is scrolled, and any of them can be enlarged.
    property real zoom: 1
    property point pan: Qt.point(0, 0)
    // The room over a long capture for the bars.
    readonly property real margin: 92
    readonly property bool tall: kind === "image" && crop.height * zoom > height
    readonly property var cropOnScreen: ({x: crop.x * zoom + pan.x, y: crop.y * zoom + pan.y, width: crop.width * zoom, height: crop.height * zoom})

    // A window that has just been made has no size yet.
    Component.onCompleted: fit()
    onWidthChanged: fit()
    onHeightChanged: fit()
    function fit() {
        if (kind !== "image") {
            zoom = 1;
            pan = Qt.point(0, 0);
            return;
        }
        // The whole width; of the height, what fits under the bars.
        zoom = Math.min(1, (width - 80) / crop.width);
        pan = Qt.point((width - crop.width * zoom) / 2, Math.max(margin, (height - crop.height * zoom) / 2));
    }
    function zoomAt(x, y, factor) {
        const next = Math.max(.1, Math.min(12, zoom * factor)), real = next / zoom;
        pan = Qt.point(x - (x - pan.x) * real, y - (y - pan.y) * real);
        zoom = next;
    }
    function style() {
        return {colour: colour, width: thickness, font: family, size: size};
    }

    // Changes a list into another, as one step of Undo.
    function commit(shapes) {
        history = Draw.commit(history, shapes);
    }
    function settle() {
        if (!draft)
            return;
        const shape = draft, index = draftIndex;
        writer.active = false;
        draft = null;
        if (!Draw.worthKeeping(shape)) {
            if (index >= 0) {
                commit(shapes.filter((each, place) => place !== index));
                selected = -1;
            }
        } else if (index < 0) {
            commit(shapes.concat([shape]));
            // Not what was drawn by hand: its handles would be in the way of the next stroke.
            selected = Draw.STROKES.includes(shape.tool) ? -1 : shapes.length - 1;
        } else if (shape !== shapes[index]) {
            commit(shapes.map((each, place) => place === index ? shape : each));
        }
        editor.forceActiveFocus();
    }
    function drop() {
        writer.active = false;
        draft = null;
        editor.forceActiveFocus();
    }
    function restyle(changes) {
        if (draft)
            draft = Draw.edit(draft, changes);
        else if (selection)
            commit(shapes.map((shape, index) => index === selected ? Draw.edit(shape, changes) : shape));
    }
    function pickColour(value) {
        colour = value;
        restyle({colour: value});
        capture.setOption("colour", value);
    }
    function pickThickness(value) {
        thickness = value;
        restyle({width: value});
        capture.setOption("width", value);
    }
    function pickFamily(value) {
        family = value;
        if (held?.tool === "text")
            restyle({font: value});
        capture.setOption("font", value);
    }
    function pickSize(value) {
        size = value;
        if (held?.tool === "text")
            restyle({size: value});
        capture.setOption("size", value);
    }
    function pickTool(name) {
        settle();
        tool = name;
        if (name !== "select")
            selected = -1;
    }
    function erase() {
        if (selection)
            commit(shapes.filter((shape, index) => index !== selected));
        selected = -1;
    }
    function undo() {
        settle();
        history = Draw.undo(history);
        selected = -1;
    }
    function redo() {
        settle();
        history = Draw.redo(history);
        selected = -1;
    }
    function write(shape, index) {
        draft = shape;
        draftIndex = index;
        selected = index;
        family = shape.font;
        size = shape.size;
        colour = shape.colour;
        writer.active = true;
    }
    function closePopups() {
        const open = paletteOpen || toolbar.open || modes.menuOpen || (textBar.item?.listOpen ?? false);
        paletteOpen = false;
        toolbar.open = "";
        modes.closeMenu();
        textBar.item?.closeList();
        return open;
    }

    // Makes the picture and ends. Without drawings the script cuts it from the frozen screen.
    function finish(save, then) {
        if (busy || !page.ready)
            return;
        settle();
        closePopups();
        const job = {save: save};
        if (!shapes.length && kind !== "image") {
            if (kind === "window" && !real)
                Object.assign(job, {window: choice.window, background: capture.background});
            else
                Object.assign(job, {screen: frozen, box: Region.pixels(crop, ratio)});
            capture.finish(job, then);
            return;
        }
        capture.stage = "finishing";
        exportStrips(0, [], files => capture.finish(Object.assign(job, {strips: files}), then));
    }
    // A texture has a limit: a long capture is drawn in pieces that the script joins.
    function exportStrips(top, files, done) {
        const limit = 4096, width = Math.round(crop.width * ratio), height = Math.round(crop.height * ratio);
        const rows = Math.min(limit, height - top);
        const grab = Qt.size(Region.grabLength(width, scaling), Region.grabLength(rows, scaling));
        strip = {x: crop.x, y: crop.y + top / ratio, width: grab.width * scaling / ratio, height: grab.height * scaling / ratio};
        const clear = kind === "window" && capture.background === "transparent";
        page.grabToImage(grabbed => {
            const file = capture.shot.folder + "/strip-" + files.length + (clear ? ".png" : ".ppm");
            grabbed.saveToFile(file);
            const all = files.concat([{file: file, width: width, height: rows}]);
            if (top + rows < height) {
                exportStrips(top + rows, all, done);
            } else {
                strip = null;
                done(all);
            }
        }, grab);
    }

    Keys.onPressed: event => {
        const control = event.modifiers & Qt.ControlModifier, shift = event.modifiers & Qt.ShiftModifier, key = event.key;
        const nudge = {[Qt.Key_Left]: [-1, 0], [Qt.Key_Right]: [1, 0], [Qt.Key_Up]: [0, -1], [Qt.Key_Down]: [0, 1]}[key];
        event.accepted = true;
        if (busy)
            return;
        if (key === Qt.Key_Escape) {
            if (closePopups())
                return;
            if (draft)
                draft.tool === "polyline" ? endPolyline() : drop();
            else if (selected >= 0)
                selected = -1;
            else
                capture.cancel();
        } else if (key === Qt.Key_Return || key === Qt.Key_Enter) {
            draft?.tool === "polyline" ? endPolyline() : finish(false);
        } else if (control && key === Qt.Key_S) {
            finish(true);
        } else if (control && key === Qt.Key_C) {
            finish(false);
        } else if (control && key === Qt.Key_0) {
            fit();
        } else if (control && (key === Qt.Key_Y || (shift && key === Qt.Key_Z))) {
            redo();
        } else if (key === Qt.Key_Z) {
            undo();
        } else if (key === Qt.Key_X) {
            redo();
        } else if (key === Qt.Key_P) {
            pin();
        } else if (key === Qt.Key_Q) {
            paletteOpen = !paletteOpen;
        } else if (key === Qt.Key_Delete || key === Qt.Key_Backspace) {
            erase();
        } else if (key === Qt.Key_Plus || key === Qt.Key_Minus) {
            pickThickness(Math.max(1, Math.min(20, thickness + (key === Qt.Key_Plus ? 1 : -1))));
        } else if (nudge && selection) {
            const by = shift ? 10 : 1;
            commit(shapes.map((shape, index) => index === selected ? Draw.move(shape, nudge[0] * by, nudge[1] * by) : shape));
        } else {
            const wanted = (shift ? "⇧" : "") + String.fromCharCode(key);
            const found = Object.keys(toolbar.tools).find(name => toolbar.tools[name].key === wanted);
            if (found && !control)
                pickTool(found);
            else
                event.accepted = false;
        }
    }
    function pin() {
        // Where it is now; it is moved from there.
        const at = cropOnScreen, name = output.name;
        finish(false, answer => capture.pin({file: answer.file, output: name, x: at.x, y: at.y, width: at.width, height: at.height}));
    }
    function endPolyline() {
        // The last point is the one that follows the pointer.
        const points = draft.points.slice(0, -1);
        draft = Draw.edit(draft, {points: points});
        settle();
    }

    Rectangle {
        anchors.fill: parent
        color: "black"
        opacity: editor.kind === "region" || editor.kind === "screen" ? .45 : .62
    }
    MouseArea {
        id: pointer
        anchors.fill: parent
        hoverEnabled: true
        enabled: !editor.busy
        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
        // What the button that is down does: {kind, ...}.
        property var doing: null
        property string over: ""
        function desk(mouse) {
            return {x: (mouse.x - editor.pan.x) / editor.zoom, y: (mouse.y - editor.pan.y) / editor.zoom};
        }
        readonly property real reach: 8 / editor.zoom
        readonly property bool resizable: editor.kind !== "window"
        function edgeAt(at) {
            return resizable ? Region.handleAt(editor.crop, at.x, at.y, reach, true) : "";
        }
        cursorShape: doing?.kind === "pan" ? Qt.ClosedHandCursor : over === "move" ? Qt.SizeAllCursor : over ? Region.cursor(over)
            : editor.tool === "select" ? Qt.ArrowCursor : editor.tool === "text" ? Qt.IBeamCursor : Qt.CrossCursor
        function look(at) {
            const handle = editor.held ? Draw.handleAt(editor.held, at.x, at.y, reach) : null;
            over = typeof handle === "string" ? handle : handle !== null ? "move"
                : editor.held && (editor.tool === "select" || editor.writing) && Draw.touches(editor.held, at.x, at.y, reach) ? "move"
                : edgeAt(at) || (editor.tool === "select" && Draw.shapeAt(editor.shapes, at.x, at.y, reach) >= 0 ? "move" : "");
        }
        onPressed: mouse => {
            const at = desk(mouse);
            editor.forceActiveFocus();
            if (mouse.button === Qt.MiddleButton) {
                doing = {kind: "pan", x: mouse.x - editor.pan.x, y: mouse.y - editor.pan.y};
                return;
            }
            // With a tool picked from a list, the same press starts to draw.
            if (editor.closePopups() && editor.tool === "select")
                return;
            if (mouse.button === Qt.RightButton) {
                editor.draft?.tool === "polyline" ? editor.endPolyline() : editor.pickTool("select");
                return;
            }
            if (editor.draft?.tool === "polyline") {
                // A new corner; the last point goes on with the pointer.
                editor.draft = Draw.edit(editor.draft, {points: editor.draft.points.concat([at])});
                return;
            }
            const held = editor.held, handle = held ? Draw.handleAt(held, at.x, at.y, reach) : null;
            if (handle !== null) {
                doing = {kind: "handle", key: handle, shape: held};
                grab(held);
                return;
            }
            if (held && (editor.writing || editor.tool === "select") && Draw.touches(held, at.x, at.y, reach)) {
                doing = {kind: "move", from: at, shape: held};
                grab(held);
                return;
            }
            if (editor.writing) {
                editor.settle();
                return;
            }
            const edge = edgeAt(at);
            if (edge) {
                doing = {kind: "region", edge: edge, box: editor.crop};
                return;
            }
            const hit = Draw.shapeAt(editor.shapes, at.x, at.y, reach / 2);
            if (editor.tool === "select") {
                editor.selected = hit;
                if (hit >= 0) {
                    doing = {kind: "move", from: at, shape: editor.shapes[hit]};
                    grab(editor.shapes[hit]);
                } else if (editor.kind === "region") {
                    doing = {kind: "crop", from: at, box: editor.crop};
                }
                return;
            }
            if (editor.tool === "text") {
                if (hit >= 0 && editor.shapes[hit].tool === "text")
                    editor.write(editor.shapes[hit], hit);
                else
                    editor.write(Draw.create("text", at.x, at.y - editor.size * .7, editor.style()), -1);
                return;
            }
            editor.selected = -1;
            let shape = Draw.create(editor.tool, at.x, at.y, editor.style());
            if (editor.tool === "badge")
                shape = Draw.edit(shape, {number: Draw.nextNumber(editor.shapes)});
            if (editor.tool === "polyline")
                shape = Draw.edit(shape, {points: shape.points.concat([at])});
            editor.draftIndex = -1;
            editor.draft = shape;
            doing = editor.tool === "polyline" ? null : {kind: "draw"};
        }
        function grab(shape) {
            if (!editor.draft) {
                editor.draftIndex = editor.selected;
                editor.draft = shape;
            }
        }
        onPositionChanged: mouse => {
            const at = desk(mouse), shift = !!(mouse.modifiers & Qt.ShiftModifier);
            if (!doing) {
                if (editor.draft?.tool === "polyline")
                    editor.draft = Draw.extend(editor.draft, at.x, at.y, shift);
                else
                    look(at);
                return;
            }
            switch (doing.kind) {
            case "pan":
                editor.pan = Qt.point(mouse.x - doing.x, mouse.y - doing.y);
                break;
            case "handle":
                editor.draft = editor.writing ? Draw.edit(editor.draft, {points: Draw.reshape(doing.shape, doing.key, at.x, at.y, shift).points}) : Draw.reshape(doing.shape, doing.key, at.x, at.y, shift);
                break;
            case "move": {
                const moved = Draw.move(doing.shape, at.x - doing.from.x, at.y - doing.from.y);
                editor.draft = Draw.edit(editor.draft, {points: moved.points});
                break;
            }
            case "region":
                editor.crop = Region.snap(Region.resize(doing.box, doing.edge, at.x, at.y, shift), editor.extent.width, editor.extent.height, editor.ratio);
                break;
            case "crop":
                editor.crop = Region.snap(Region.move(doing.box, at.x - doing.from.x, at.y - doing.from.y, editor.output.width, editor.output.height), editor.output.width, editor.output.height, editor.ratio);
                break;
            case "draw":
                editor.draft = Draw.extend(editor.draft, at.x, at.y, shift);
                break;
            }
        }
        onReleased: mouse => {
            const was = doing;
            doing = null;
            if (!was)
                return;
            if (was.kind === "region" && (editor.crop.width < 4 || editor.crop.height < 4))
                editor.crop = was.box;
            // A text goes on being written after its box is moved.
            if (["draw", "handle", "move"].includes(was.kind) && !editor.writing)
                editor.settle();
            if (editor.writing)
                writer.item?.forceActiveFocus();
            look(desk(mouse));
        }
        onCanceled: {
            doing = null;
            if (!editor.writing)
                editor.settle();
        }
        onDoubleClicked: mouse => {
            if (editor.draft?.tool === "polyline") {
                // Both clicks of it added a point on the same place.
                editor.draft = Draw.edit(editor.draft, {points: editor.draft.points.slice(0, -1)});
                editor.endPolyline();
                return;
            }
            const at = desk(mouse), hit = Draw.shapeAt(editor.shapes, at.x, at.y, reach / 2);
            if (hit >= 0 && editor.shapes[hit].tool === "text") {
                doing = null;
                editor.draft = null;
                editor.write(editor.shapes[hit], hit);
            }
        }
        onWheel: wheel => {
            if (editor.tall && !(wheel.modifiers & Qt.ControlModifier)) {
                const least = editor.height - 30 - (editor.crop.y + editor.crop.height) * editor.zoom;
                editor.pan = Qt.point(editor.pan.x, Math.max(Math.min(least, editor.margin), Math.min(editor.margin, editor.pan.y + wheel.angleDelta.y)));
            } else {
                editor.zoomAt(wheel.x, wheel.y, wheel.angleDelta.y > 0 ? 1.15 : 1 / 1.15);
            }
        }
    }

    Item {
        id: board
        transform: [
            Scale { xScale: editor.zoom; yScale: editor.zoom },
            Translate { x: editor.pan.x; y: editor.pan.y }
        ]
        // What a transparent picture lets through; it is not exported.
        Image {
            x: editor.crop.x
            y: editor.crop.y
            width: editor.crop.width
            height: editor.crop.height
            visible: editor.kind === "window" && !editor.real
            fillMode: Image.Tile
            smooth: false
            source: "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' width='16' height='16'><rect width='16' height='16' fill='white'/><path d='M0 0h8v8H0zM8 8h8v8H8z' fill='%23cccccc'/></svg>"
        }
        EditorPage {
            id: page
            piece: editor.strip ?? editor.crop
            tiles: editor.tiles
            background: editor.kind === "window" && !editor.real && editor.capture.background !== "transparent" ? editor.capture.background : "transparent"
            shapes: editor.drawn
            writing: editor.writing ? editor.draftPlace : -1
            ratio: editor.ratio
        }
        Rectangle {
            readonly property real line: 1.5 / editor.zoom
            x: editor.crop.x - line
            y: editor.crop.y - line
            width: editor.crop.width + 2 * line
            height: editor.crop.height + 2 * line
            color: "transparent"
            border.width: line
            border.color: Theme.accent
        }
        // The box of a text while it is written.
        Loader {
            id: writer
            active: false
            readonly property var box: editor.draft ? Draw.bounds(editor.draft) : null
            onLoaded: item.forceActiveFocus()
            sourceComponent: TextEdit {
                x: writer.box?.x ?? 0
                y: writer.box?.y ?? 0
                width: writer.box?.width ?? 0
                textFormat: TextEdit.PlainText
                color: editor.draft?.colour ?? "white"
                wrapMode: TextEdit.Wrap
                font.family: editor.draft?.font ?? ""
                font.pixelSize: editor.draft?.size ?? 20
                selectByMouse: true
                selectionColor: Theme.accent
                selectedTextColor: Theme.onAccent
                renderType: TextEdit.CurveRendering
                // Not a binding: its height changes before its text is known here, and the old one would come back.
                Component.onCompleted: {
                    text = editor.draft.text;
                    cursorPosition = length;
                }
                onTextChanged: if (editor.draft && text !== editor.draft.text)
                    editor.draft = Draw.edit(editor.draft, {text: text})
                // The box grows with what is written in it.
                onContentHeightChanged: grow()
                function grow() {
                    const box = writer.box;
                    if (editor.draft && contentHeight > box.height + .5)
                        editor.draft = Draw.edit(editor.draft, {points: [{x: box.x, y: box.y}, {x: box.x + box.width, y: box.y + contentHeight}]});
                }
                Keys.onPressed: event => {
                    if (event.key === Qt.Key_Escape)
                        editor.closePopups() || editor.drop();
                    else if ((event.key === Qt.Key_Return || event.key === Qt.Key_Enter) && event.modifiers & Qt.ControlModifier)
                        editor.settle();
                    else
                        return;
                    event.accepted = true;
                }
            }
        }
        Rectangle {
            readonly property var box: editor.held && (Draw.BOXES.includes(editor.held.tool) || Draw.STROKES.includes(editor.held.tool) || editor.held.tool === "badge") ? Draw.bounds(editor.held) : null
            readonly property real line: 1 / editor.zoom
            visible: !!box
            x: (box?.x ?? 0) - line
            y: (box?.y ?? 0) - line
            width: (box?.width ?? 0) + 2 * line
            height: (box?.height ?? 0) + 2 * line
            color: "transparent"
            border.width: line
            border.color: Theme.accent
            opacity: .8
        }
        Repeater {
            model: editor.busy ? [] : (pointer.resizable ? Region.handles(editor.crop) : []).concat(editor.held ? Draw.handles(editor.held) : [])
            Rectangle {
                required property var modelData
                readonly property real side: 9 / editor.zoom
                x: modelData.x - side / 2
                y: modelData.y - side / 2
                width: side
                height: side
                radius: side / 2
                color: "white"
                border.width: 1.5 / editor.zoom
                border.color: Theme.accent
            }
        }
    }

    SizeLabel {
        visible: pointer.doing?.kind === "region"
        box: editor.cropOnScreen
        ratio: editor.ratio / editor.zoom
        bounds: editor
    }
    Item {
        id: bars
        // A long picture goes by under them.
        readonly property var place: editor.kind === "image" ? {x: Math.round((editor.width - width) / 2), y: 20} : Region.barPlace(editor.cropOnScreen, {width: width, height: height}, editor)
        // The lists open to the side with room.
        readonly property bool upwards: y > 300
        visible: !editor.busy
        width: Math.max(toolbar.width, modes.width)
        height: toolbar.height + (modes.visible ? modes.height + 6 : 0)
        // Taken by an empty part, they go out of the way of what is under them.
        property point moved: Qt.point(0, 0)
        x: Math.max(0, Math.min(editor.width - width, place.x + moved.x))
        y: Math.max(0, Math.min(editor.height - height, place.y + moved.y))
        DragHandler {
            property point from
            target: null
            onActiveChanged: if (active)
                from = Qt.point(bars.x - bars.place.x, bars.y - bars.place.y)
            onActiveTranslationChanged: if (active)
                bars.moved = Qt.point(from.x + activeTranslation.x, from.y + activeTranslation.y)
        }
        EditorToolbar {
            id: toolbar
            z: open ? 2 : 1
            anchors.horizontalCenter: parent.horizontalCenter
            tool: editor.tool
            colour: editor.colour
            saves: editor.capture.saves
            canUndo: editor.history.past.length > 0
            canRedo: editor.history.future.length > 0
            upwards: bars.upwards
            extras: [
                {id: "pin", icon: "keep", label: Language.tr("Fijar en la pantalla", "Pin on the screen"), key: "P"},
                {id: "save", icon: "save", label: Language.tr("Guardar en Capturas", "Save with the screenshots"), key: "Ctrl+S"},
                {id: "erase", icon: "delete", label: Language.tr("Borrar lo elegido", "Delete the selection"), key: Language.tr("Supr", "Del"), disabled: !editor.selection},
                {id: "clear", icon: "layers_clear", label: Language.tr("Borrar todo lo dibujado", "Delete all the drawings"), disabled: !editor.shapes.length},
                {id: "fit", icon: "fit_screen", label: Language.tr("Tamaño original", "Original size"), key: "Ctrl+0"}
            ]
            onToolPicked: name => editor.pickTool(name)
            onOpenChanged: if (open) {
                editor.paletteOpen = false;
                modes.closeMenu();
            }
            onColoursRequested: {
                const was = editor.paletteOpen;
                editor.closePopups();
                editor.paletteOpen = !was;
            }
            onUndoRequested: editor.undo()
            onRedoRequested: editor.redo()
            onCancelled: editor.capture.cancel()
            onConfirmed: editor.finish(false)
            onExtraPicked: id => {
                if (id === "pin")
                    editor.pin();
                else if (id === "save")
                    editor.finish(true);
                else if (id === "erase")
                    editor.erase();
                else if (id === "clear") {
                    editor.drop();
                    editor.selected = -1;
                    editor.commit([]);
                } else
                    editor.fit();
            }
        }
        CaptureBar {
            id: modes
            z: menuOpen ? 3 : 0
            anchors.horizontalCenter: parent.horizontalCenter
            y: toolbar.height + 6
            capture: editor.capture
            kind: editor.kind
            upwards: bars.upwards
            visible: editor.kind !== "image"
            onScreenRequested: {
                // The whole screen keeps what was drawn on a region: both are the same picture.
                if (editor.kind === "window")
                    editor.capture.chooseAgain();
                else
                    editor.crop = {x: 0, y: 0, width: editor.output.width, height: editor.output.height};
            }
            onModeRequested: editor.capture.chooseAgain()
        }
        Loader {
            active: editor.paletteOpen
            z: 4
            x: Math.max(8 - bars.x, toolbar.x)
            y: bars.upwards ? -height - 8 : toolbar.height + 8
            sourceComponent: PalettePopup {
                colour: editor.colour
                thickness: editor.thickness
                thick: editor.held?.tool !== "text"
                onColourPicked: colour => editor.pickColour(colour)
                onThicknessPicked: thickness => editor.pickThickness(thickness)
                onClosed: {
                    editor.paletteOpen = false;
                    editor.writing ? writer.item.forceActiveFocus() : editor.forceActiveFocus();
                }
            }
        }
    }
    Loader {
        id: textBar
        active: editor.held?.tool === "text" && !editor.busy && pointer.doing === null
        readonly property var box: active ? Draw.bounds(editor.held) : {x: 0, y: 0, width: 0, height: 0}
        readonly property real under: (box.y + box.height) * editor.zoom + editor.pan.y + 14
        readonly property bool fits: under + height + 8 < editor.height
        x: Math.max(8, Math.min(editor.width - width - 8, box.x * editor.zoom + editor.pan.x))
        y: fits ? under : box.y * editor.zoom + editor.pan.y - height - 14
        sourceComponent: TextBar {
            family: editor.family
            size: editor.size
            colour: editor.colour
            upwards: textBar.y > editor.height - 360
            onFamilyPicked: family => editor.pickFamily(family)
            onSizePicked: size => editor.pickSize(size)
            onColoursRequested: editor.paletteOpen = !editor.paletteOpen
            onDone: editor.writing ? writer.item.forceActiveFocus() : editor.forceActiveFocus()
        }
    }
}
