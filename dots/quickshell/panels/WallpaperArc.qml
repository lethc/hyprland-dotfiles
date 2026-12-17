pragma ComponentBehavior: Bound
import Quickshell.Widgets
import QtQuick
import "../core"
import "../widgets"

// The contents of the wallpaper picker: an arc of previews floating over the
// desktop, with a pill below it that holds its own search field, the light and
// dark tabs and a button that picks at random, and a smaller pill with the name.
// The dark wallpapers sit to the left of the middle and the light ones to the
// right. The window around it (WallpaperPicker) loads the list and runs the
// commands.
Item {
    id: picker

    readonly property real cellW: Math.min(380, width * 0.26)
    // The height that fits the arc, the name and the bar when the window is free to choose.
    readonly property real fittingHeight: cellW * 0.62 * 1.9 + 6 + caption.height + 10 + bar.height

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
    // {path, name, mode}; mode is "light", "dark" or "" when unknown.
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
    // The tab to go back to when the search is cleared; empty when not searching.
    property string tabBeforeSearch: ""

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
        tabBeforeSearch = "";
        search.text = "";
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
        // The tabs count what the search finds, not the whole folder.
        const found = prepared.filter(entry => words.every(word => entry.key.includes(word)));
        counts = {
            "all": found.length,
            "dark": found.filter(entry => entry.item.mode === "dark").length,
            "light": found.filter(entry => entry.item.mode === "light").length
        };
        settling = true;
        shown = found.filter(entry => tab === "all" || entry.item.mode === tab).sort((a, b) => a.rank - b.rank || a.order - b.order).map(entry => entry.item);
        Qt.callLater(centre);
    }
    // A search looks through the light and the dark wallpapers alike, by name only:
    // the tab moves to All while there is a query and goes back when it is cleared,
    // unless it was changed by hand in the meantime.
    function searchEdited() {
        const searching = search.text.trim().length > 0;
        if (searching && !tabBeforeSearch) {
            tabBeforeSearch = tab;
            if (tab !== "all") {
                tab = "all";
                return;
            }
        } else if (!searching && tabBeforeSearch) {
            const back = tabBeforeSearch;
            tabBeforeSearch = "";
            if (tab === "all" && back !== "all") {
                tab = back;
                return;
            }
        }
        refilter();
    }
    function tint(mode) {
        return mode === "light" ? Theme.yellow : Theme.purple;
    }

    onItemsChanged: {
        prepared = items.map((item, order) => ({
                    "item": item,
                    "order": order,
                    "rank": item.mode === "dark" ? 0 : item.mode === "light" ? 2 : 1,
                    "key": fold(item.name)
                }));
        chooseTab();
        refilter();
    }
    onTabChanged: refilter()

    // The arc: the middle card faces front and the others fall away to the
    // sides, smaller, tilted and fainter.
    PathView {
        id: arc

        readonly property real cellH: picker.cellW * 0.62
        readonly property real cellW: picker.cellW
        readonly property real rise: height * 0.17
        // Half the width of the path: nine cards fill it, fewer use proportionally less.
        readonly property real span: Math.min(width / 2, Math.max(1, count) * width / 18)
        readonly property real apex: height * 0.46

        anchors.bottom: caption.top
        anchors.bottomMargin: 6
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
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


    // What is in the middle, or why there is nothing: a small pill, so it reads over any wallpaper.
    GlassSurface {
        id: caption

        anchors.bottom: bar.top
        anchors.bottomMargin: 10
        anchors.horizontalCenter: parent.horizontalCenter
        height: 30
        radius: DesktopStyle.i3 ? 0 : height / 2
        width: Math.min(picker.width - 24, (notice.visible ? notice.implicitWidth : label.implicitWidth) + 28)

        // Clicks on the pill stay on the pill; the rest of the window closes the picker.
        MouseArea {
            anchors.fill: parent
        }
        Row {
            id: label

            anchors.centerIn: parent
            spacing: 8
            visible: !notice.visible

            Text {
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.text
                elide: Text.ElideMiddle
                font.family: Appearance.uiFont
                font.pixelSize: 13
                font.weight: Font.DemiBold
                objectName: "wallpaper-name"
                text: picker.focused ? picker.focused.name : ""
                width: Math.min(implicitWidth, Math.max(80, picker.width - 240))
            }
            Text {
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.muted
                font.family: Appearance.uiFont
                font.pixelSize: 12
                objectName: "wallpaper-info"
                text: picker.focused ? [picker.modeLabel(picker.focused.mode), (arc.currentIndex + 1) + " / " + picker.shown.length].filter(part => part).join(" · ") : ""
            }
        }
        Text {
            id: notice

            anchors.centerIn: parent
            color: picker.error ? Theme.red : Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 13
            objectName: "wallpaper-notice"
            text: picker.error ? picker.error : picker.loading ? Language.tr("Cargando fondos…", "Loading wallpapers…") : Language.tr("Ningún fondo coincide con la búsqueda.", "No wallpaper matches the search.")
            visible: picker.error.length > 0 || picker.loading || picker.shown.length === 0
        }
    }

    // Search, mode tabs and the random button in one pill.
    GlassSurface {
        id: bar

        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        height: 48
        radius: DesktopStyle.i3 ? 0 : height / 2
        width: Math.min(picker.width - 24, controls.implicitWidth + 28)

        MouseArea {
            anchors.fill: parent
        }
        Row {
            id: controls

            anchors.centerIn: parent
            spacing: 10

            Item {
                anchors.verticalCenter: parent.verticalCenter
                height: 32
                width: Math.max(120, Math.min(200, picker.width * 0.22))

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.muted
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 19
                    text: "search"
                    x: 2
                }
                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    color: Theme.muted
                    elide: Text.ElideRight
                    font.family: Appearance.uiFont
                    font.pixelSize: 13
                    text: Language.tr("Buscar fondo…", "Search wallpapers…")
                    visible: !search.text.length
                    width: parent.width - 30
                    x: 30
                }
                TextInput {
                    id: search

                    anchors.fill: parent
                    anchors.leftMargin: 30
                    clip: true
                    color: Theme.text
                    font.family: Appearance.uiFont
                    font.pixelSize: 13
                    objectName: "wallpaper-search"
                    selectByMouse: true
                    verticalAlignment: TextInput.AlignVCenter

                    // The arrows and Tab belong to the arc: a search is a few words.
                    // Left, Right, Tab and Shift+Tab go to the previous or next wallpaper,
                    // PageUp and PageDown skip five, Up and Down change the mode.
                    Keys.onPressed: event => {
                        const ctrl = event.modifiers & Qt.ControlModifier;
                        if (event.key === Qt.Key_Left || event.key === Qt.Key_Backtab || (event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier))) {
                            arc.decrementCurrentIndex();
                        } else if (event.key === Qt.Key_Right || event.key === Qt.Key_Tab) {
                            arc.incrementCurrentIndex();
                        } else if (event.key === Qt.Key_PageUp) {
                            arc.currentIndex = Math.max(0, arc.currentIndex - 5);
                        } else if (event.key === Qt.Key_PageDown) {
                            arc.currentIndex = Math.min(picker.shown.length - 1, arc.currentIndex + 5);
                        } else if (event.key === Qt.Key_Up || event.key === Qt.Key_Down) {
                            picker.cycleTab(event.key === Qt.Key_Up ? -1 : 1);
                        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                            picker.apply(true);
                        } else if (ctrl && event.key === Qt.Key_R) {
                            picker.random();
                        } else if (event.key === Qt.Key_Escape) {
                            picker.closeRequested();
                        } else {
                            return;
                        }
                        event.accepted = true;
                    }
                    onTextChanged: picker.searchEdited()
                }
            }
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                color: Appearance.divider
                height: 20
                width: 1
            }
            Row {
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4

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
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                color: Appearance.divider
                height: 20
                width: 1
            }
            Rectangle {
                id: dice

                anchors.verticalCenter: parent.verticalCenter
                color: diceArea.containsMouse && diceArea.enabled ? Appearance.control : "transparent"
                height: 32
                objectName: "wallpaper-random"
                radius: DesktopStyle.i3 ? 0 : 16
                width: 32

                signal clicked

                Text {
                    anchors.centerIn: parent
                    color: picker.shown.length > 0 ? Theme.accent : Theme.muted
                    font.family: "Material Symbols Rounded"
                    font.pixelSize: 21
                    text: "casino"
                }
                MouseArea {
                    id: diceArea

                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    enabled: picker.shown.length > 0
                    hoverEnabled: true

                    onClicked: dice.clicked()
                }
                ControlToolTip {
                    text: Language.tr("Aleatorio (Ctrl+R)", "Random (Ctrl+R)")
                    visible: diceArea.containsMouse
                }
                onClicked: picker.random()
            }
        }
    }
}
