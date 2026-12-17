pragma ComponentBehavior: Bound
import Quickshell.Widgets
import QtQuick
import "../core"
import "../widgets"

// The contents of the wallpaper picker: its own search field, the light and
// dark tabs, a button that picks at random and an arc of previews. The dark
// wallpapers sit to the left of the middle and the light ones to the right.
// The window around it (WallpaperPicker) loads the list and runs the commands.
Item {
    id: picker

    property bool busy: false
    property var counts: ({
            "all": 0,
            "dark": 0,
            "light": 0
        })
    // The path of the wallpaper on the desktop now.
    property string current: ""
    property string error: ""
    readonly property var focused: shown.length ? shown[Math.max(0, Math.min(shown.length - 1, arc.currentIndex))] : null
    // {path, name, mode, group}; mode is "light", "dark" or "" when unknown.
    property var items: []
    property string focusPath: ""
    property bool loading: false
    property bool pickTab: false
    property var prepared: []
    property var shown: []
    // True from replacing the list until the view is put back in place.
    property bool settling: false
    // all, light or dark.
    property string tab: "all"
    property bool withGroup: true

    signal applyRequested(string path, bool close)
    signal closeRequested

    function apply(close) {
        if (!focused)
            return;
        current = focused.path;
        applyRequested(focused.path, close);
    }
    function cycleTab(step) {
        const order = ["all", "light", "dark"];
        tab = order[(order.indexOf(tab) + step + order.length) % order.length];
    }
    // Back on the card that was in the middle, else on the wallpaper in use,
    // else the first; the list was replaced and the view starts over at 0.
    function centre() {
        if (shown.length) {
            let at = focusPath ? shown.findIndex(item => item.path === focusPath) : -1;
            if (at < 0 && !search.text.trim())
                at = shown.findIndex(item => item.path === current);
            at = Math.max(0, at);
            jump(at);
            focusPath = shown[at].path;
        } else {
            focusPath = "";
        }
        settling = false;
    }
    function fold(text) {
        return text.normalize("NFD").replace(/[̀-ͯ]/g, "").toLowerCase();
    }
    // To a card with no spin through the hundreds in between, which would all decode.
    function jump(at) {
        const duration = arc.highlightMoveDuration;
        arc.highlightMoveDuration = 0;
        arc.currentIndex = at;
        arc.highlightMoveDuration = duration;
    }
    function modeLabel(mode) {
        return mode === "light" ? Language.tr("Claro", "Light") : mode === "dark" ? Language.tr("Oscuro", "Dark") : "";
    }
    // A fresh start each time the picker opens: the mode the desktop has now.
    function open() {
        search.text = "";
        withGroup = true;
        focusPath = "";
        pickTab = true;
        chooseTab();
        refilter();
        search.forceActiveFocus();
    }
    // The list can arrive after the picker opened; the tab waits for it.
    function chooseTab() {
        if (!pickTab || !items.length)
            return;
        pickTab = false;
        const mode = Theme.mode === "light" ? "light" : "dark";
        tab = items.some(item => item.mode === mode) ? mode : "all";
    }
    function random() {
        const count = shown.length;
        if (!count)
            return;
        let at = Math.floor(Math.random() * count);
        if (count > 1 && at === arc.currentIndex)
            at = (at + 1 + Math.floor(Math.random() * (count - 1))) % count;
        jump(at);
        apply(false);
    }
    function refilter() {
        const words = fold(search.text.trim()).split(/\s+/).filter(word => word.length);
        const base = prepared.filter(entry => withGroup || !entry.item.group);
        counts = {
            "all": base.length,
            "dark": base.filter(entry => entry.item.mode === "dark").length,
            "light": base.filter(entry => entry.item.mode === "light").length
        };
        settling = true;
        shown = base.filter(entry => (tab === "all" || entry.item.mode === tab) && words.every(word => entry.key.includes(word))).sort((a, b) => a.rank - b.rank || a.order - b.order).map(entry => entry.item);
        Qt.callLater(centre);
    }
    function tint(mode) {
        return mode === "light" ? Theme.yellow : Theme.purple;
    }

    onItemsChanged: {
        prepared = items.map((item, order) => ({
                    "item": item,
                    "order": order,
                    "rank": item.mode === "dark" ? 0 : item.mode === "light" ? 2 : 1,
                    "key": fold([item.name, item.group, item.mode === "light" ? "claro light" : item.mode === "dark" ? "oscuro dark" : ""].join(" "))
                }));
        chooseTab();
        refilter();
    }
    onTabChanged: refilter()
    onWithGroupChanged: refilter()

    // Search, mode tabs, group switch and the random button.
    Item {
        id: header

        height: 34
        width: parent.width

        Rectangle {
            id: field

            border.color: Theme.accent
            border.width: search.activeFocus ? 1 : 0
            color: Appearance.control
            height: parent.height
            radius: DesktopStyle.i3 ? 0 : 12
            width: Math.min(250, picker.width * 0.3)

            Text {
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.muted
                font.family: "Material Symbols Rounded"
                font.pixelSize: 18
                text: "search"
                x: 10
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 13
                text: Language.tr("Buscar fondo…", "Search wallpapers…")
                visible: !search.text.length
                x: 36
            }
            TextInput {
                id: search

                anchors.fill: parent
                anchors.leftMargin: 36
                anchors.rightMargin: 10
                clip: true
                color: Theme.text
                font.family: Appearance.uiFont
                font.pixelSize: 13
                objectName: "wallpaper-search"
                selectByMouse: true
                verticalAlignment: TextInput.AlignVCenter

                // The arrows belong to the arc: a search is a few words.
                Keys.onPressed: event => {
                    const ctrl = event.modifiers & Qt.ControlModifier;
                    if (event.key === Qt.Key_Left) {
                        arc.decrementCurrentIndex();
                    } else if (event.key === Qt.Key_Right) {
                        arc.incrementCurrentIndex();
                    } else if (event.key === Qt.Key_Up || event.key === Qt.Key_PageUp) {
                        arc.currentIndex = Math.max(0, arc.currentIndex - 5);
                    } else if (event.key === Qt.Key_Down || event.key === Qt.Key_PageDown) {
                        arc.currentIndex = Math.min(picker.shown.length - 1, arc.currentIndex + 5);
                    } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                        picker.apply(true);
                    } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                        picker.cycleTab(event.key === Qt.Key_Backtab || (event.modifiers & Qt.ShiftModifier) ? -1 : 1);
                    } else if (ctrl && event.key === Qt.Key_R) {
                        picker.random();
                    } else if (event.key === Qt.Key_Escape) {
                        picker.closeRequested();
                    } else {
                        return;
                    }
                    event.accepted = true;
                }
                onTextChanged: picker.refilter()
            }
        }
        Row {
            anchors.left: field.right
            anchors.leftMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6

            Repeater {
                model: [
                    {
                        "id": "all",
                        "text": Language.tr("Todos", "All")
                    },
                    {
                        "id": "light",
                        "text": Language.tr("Claros", "Light")
                    },
                    {
                        "id": "dark",
                        "text": Language.tr("Oscuros", "Dark")
                    }
                ]

                ChoiceChip {
                    required property var modelData

                    chosen: picker.tab === modelData.id
                    focusPolicy: Qt.NoFocus
                    implicitHeight: 30
                    objectName: "wallpaper-tab-" + modelData.id
                    text: modelData.text + " " + picker.counts[modelData.id]

                    onClicked: picker.tab = modelData.id
                }
            }
        }
        DesktopButton {
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            enabled: picker.shown.length > 0
            focusPolicy: Qt.NoFocus
            implicitHeight: 30
            leftPadding: 30
            objectName: "wallpaper-random"
            primary: true
            text: Language.tr("Aleatorio", "Random")

            onClicked: picker.random()

            Text {
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.onAccent
                font.family: "Material Symbols Rounded"
                font.pixelSize: 17
                text: "casino"
                x: 9
            }
        }
    }

    // The arc: the middle card faces front and the others fall away to the
    // sides, smaller, tilted and fainter.
    PathView {
        id: arc

        readonly property real cellH: cellW * 0.62
        readonly property real cellW: Math.min(280, picker.width * 0.27)
        readonly property real rise: height * 0.17
        // Half the width of the path: nine cards fill it, fewer use proportionally less.
        readonly property real span: Math.min(width / 2, Math.max(1, count) * width / 18)
        readonly property real apex: height * 0.46

        anchors.bottom: footer.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: header.bottom
        anchors.topMargin: 6
        dragMargin: height
        highlightMoveDuration: 240
        highlightRangeMode: PathView.StrictlyEnforceRange
        model: picker.shown
        objectName: "wallpaper-arc"
        pathItemCount: 9
        preferredHighlightBegin: 0.5
        preferredHighlightEnd: 0.5
        snapMode: PathView.SnapToItem

        onCurrentIndexChanged: {
            if (!picker.settling && picker.shown[currentIndex])
                picker.focusPath = picker.shown[currentIndex].path;
        }

        // A dome through the centres of the cards: PathView centres each one on its point.
        // It spreads the cards over the whole path, so with few of them the path is
        // shortened to keep them as close as in a full one instead of out at the edges.
        path: Path {
            startX: arc.width / 2 - arc.span
            startY: arc.apex + arc.rise * Math.pow(arc.span / (arc.width / 2), 2)

            PathQuad {
                controlX: arc.width / 2 - arc.span / 2
                controlY: arc.apex
                x: arc.width / 2
                y: arc.apex
            }
            PathQuad {
                controlX: arc.width / 2 + arc.span / 2
                controlY: arc.apex
                x: arc.width / 2 + arc.span
                y: arc.apex + arc.rise * Math.pow(arc.span / (arc.width / 2), 2)
            }
        }

        delegate: Item {
            id: slot

            readonly property bool centered: PathView.isCurrentItem
            readonly property real dist: Math.min(1, Math.abs(side))
            required property int index
            required property var modelData
            readonly property real side: (x + width / 2 - arc.width / 2) / (arc.width / 2)
            readonly property color tint: picker.tint(modelData.mode)

            height: arc.cellH
            opacity: (1 - 0.45 * dist) * Math.min(1, (1 - dist) * 4)
            rotation: side * 20
            scale: 1 - 0.42 * dist
            width: arc.cellW
            z: Math.round(100 * (1 - dist))

            ClippingRectangle {
                anchors.fill: parent
                color: Appearance.control
                objectName: "wallpaper-card-" + slot.index
                radius: DesktopStyle.i3 ? 0 : 12

                Image {
                    anchors.fill: parent
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                    smooth: true
                    source: "file://" + slot.modelData.path
                    sourceSize: Qt.size(arc.cellW * 2, arc.cellH * 2)
                }
                Rectangle {
                    anchors.fill: parent
                    color: "black"
                    opacity: slot.centered ? 0 : 0.1 + 0.3 * slot.dist
                }
                // The frame: the accent on the middle card, else the mode's colour.
                Rectangle {
                    anchors.fill: parent
                    border.color: slot.centered ? Theme.accent : slot.modelData.mode ? slot.tint : "transparent"
                    border.width: slot.centered ? 3 : 2
                    color: "transparent"
                    radius: DesktopStyle.i3 ? 0 : 12
                }
                // Light or dark, in the colours of the sun and the moon.
                Rectangle {
                    anchors.margins: 7
                    anchors.right: parent.right
                    anchors.top: parent.top
                    color: slot.tint
                    height: 22
                    radius: 11
                    visible: slot.modelData.mode !== ""
                    width: 22

                    Text {
                        anchors.centerIn: parent
                        color: Theme.background
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 14
                        text: slot.modelData.mode === "light" ? "light_mode" : "dark_mode"
                    }
                }
                // The one on the desktop now.
                Rectangle {
                    anchors.bottom: parent.bottom
                    anchors.left: parent.left
                    anchors.margins: 7
                    color: Qt.rgba(0, 0, 0, 0.62)
                    height: 20
                    objectName: "wallpaper-current-" + slot.index
                    radius: 10
                    visible: slot.modelData.path === picker.current
                    width: currentLabel.implicitWidth + 16

                    Text {
                        id: currentLabel

                        anchors.centerIn: parent
                        color: "white"
                        font.family: Appearance.uiFont
                        font.pixelSize: 11
                        text: Language.tr("Actual", "Current")
                    }
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor

                onClicked: {
                    if (slot.centered)
                        picker.apply(true);
                    else
                        arc.currentIndex = slot.index;
                }
            }
        }

        WheelHandler {
            property real total: 0

            // A notch is 120; a touchpad sends many small steps.
            onWheel: event => {
                total += event.angleDelta.y !== 0 ? event.angleDelta.y : event.angleDelta.x;
                while (total >= 120) {
                    total -= 120;
                    arc.decrementCurrentIndex();
                }
                while (total <= -120) {
                    total += 120;
                    arc.incrementCurrentIndex();
                }
            }
        }
    }

    Text {
        anchors.centerIn: arc
        color: picker.error ? Theme.red : Theme.muted
        font.family: Appearance.uiFont
        font.pixelSize: 14
        horizontalAlignment: Text.AlignHCenter
        objectName: "wallpaper-notice"
        text: picker.error ? picker.error : picker.loading ? Language.tr("Cargando fondos…", "Loading wallpapers…") : Language.tr("Ningún fondo coincide con la búsqueda.", "No wallpaper matches the search.")
        visible: picker.error.length > 0 || picker.loading || picker.shown.length === 0
        width: arc.width - 40
        wrapMode: Text.Wrap
    }

    Item {
        id: footer

        anchors.bottom: parent.bottom
        height: 72
        width: parent.width

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            color: Theme.text
            elide: Text.ElideMiddle
            font.family: Appearance.uiFont
            font.pixelSize: 15
            font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignHCenter
            objectName: "wallpaper-name"
            text: picker.focused ? picker.focused.name : ""
            width: Math.min(parent.width - 40, 560)
            y: 0
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 12
            objectName: "wallpaper-info"
            text: picker.focused ? [picker.modeLabel(picker.focused.mode), picker.focused.group, (arc.currentIndex + 1) + " / " + picker.shown.length].filter(part => part).join(" · ") : ""
            y: 22
        }
        Text {
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 11
            text: Language.tr("← → mover · Enter aplicar · Tab modo · Ctrl+R aleatorio · Esc cerrar", "← → move · Enter apply · Tab mode · Ctrl+R random · Esc close")
            y: parent.height - height - 4
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 11
            text: Language.tr("← oscuros · claros →", "← dark · light →")
            visible: picker.tab === "all" && picker.counts.light > 0 && picker.counts.dark > 0
            y: 42
        }
        ChoiceChip {
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            chosen: picker.withGroup
            focusPolicy: Qt.NoFocus
            implicitHeight: 24
            objectName: "wallpaper-group"
            text: Language.tr("Incluir Yeagerists", "Include Yeagerists")

            onClicked: picker.withGroup = !picker.withGroup
        }
    }
}
