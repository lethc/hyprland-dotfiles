pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Effects
import "../core"
import "../core/BarDefaults.js" as Defaults
import "../core/BarInk.js" as Ink
import "../core/BarIslands.js" as Islands
import "../core/BarPreview.js" as Preview

// The bar of a screen, in Settings. In Skyline it is drawn by the bar's own controls, in the theme
// in use (modules/bar/BarPreviewPiece.qml, loaded only then); the other styles show its icons.
Rectangle {
    id: preview
    required property string output
    required property var provider
    property string movingKey: ""
    // Height of the screen for each pixel of its width.
    property real ratio: 9 / 16
    readonly property bool skyline: DesktopStyle.skyline === true
    readonly property bool islands: skyline && Appearance.barIslands
    // As the bar does over this wallpaper (BarWindow).
    readonly property var inkPlan: skyline ? Ink.planFor(BarBackdropState.stripFor(output), Theme.background, BarBackdropState.material, Theme.text) : ({dark: false, flip: false, scrim: 0})
    readonly property var detectedLeft: BarLayout.previews[output]?.left || BarLayout.arrange(Preview.leftItems(Language.english).map(e => e.key), "left", output).map(key => Preview.leftItems(Language.english).find(e => e.key === key))
    readonly property var detectedRight: BarLayout.previews[output]?.right || BarLayout.arrangeOutput(ControlCenter.barIdsFor(output).map(id => ControlCenter.barKey(id)), "right", output).map(key => {
        const id = ControlCenter.controlIdForKey(key), info = provider.dataFor(id);
        return {
            key,
            id,
            name: info.name,
            icon: info.icon,
            iconSource: info.iconSource
        };
    })
    property var leftItems: []
    property var rightItems: []
    property bool pointerHeld: false
    function syncItems() {
        if (pointerHeld || !detectedLeft || !detectedRight)
            return;
        if (JSON.stringify(leftItems) !== JSON.stringify(detectedLeft))
            leftItems = detectedLeft;
        if (JSON.stringify(rightItems) !== JSON.stringify(detectedRight))
            rightItems = detectedRight;
    }
    onDetectedLeftChanged: syncItems()
    onDetectedRightChanged: syncItems()
    Component.onCompleted: syncItems()
    // Keep the delegate holding the grab alive through metadata/IPC refreshes.
    onPointerHeldChanged: if (!pointerHeld)
        Qt.callLater(syncItems)
    // What is drawn. A locked Skyline bar is as on the screen: without what it hides, the tray
    // folded and the system together. While its items can move, all of them are where they were put.
    readonly property var shownLeft: !skyline || BarLayout.unlocked ? leftItems : leftItems.filter(entry => (entry.look?.labels ?? entry.look?.apps)?.length !== 0)
    readonly property var shownRight: {
        if (!skyline || BarLayout.unlocked)
            return rightItems;
        const present = rightItems.filter(entry => !entry.absent);
        const keys = Defaults.foldTray(present.map(entry => entry.key), AppearanceSettings.trayExpanded);
        return (islands ? Islands.gather(keys) : keys).map(key => present.find(entry => entry.key === key) ?? {
            key: key, id: "", icon: AppearanceSettings.trayExpanded ? "chevron_right" : "chevron_left",
            name: Language.tr("Iconos de la bandeja", "Tray icons")
        });
    }
    signal dragBegin(var entry, var item, real x, real y)
    signal dragMove(var item, real x, real y)
    signal dragEnd(var item, real x, real y)
    signal dragCancel
    color: skyline ? "transparent" : Theme.alpha(Theme.blue, .12)
    radius: DesktopStyle.i3 ? 0 : skyline ? 8 : 6
    function items(side) {
        return side === "left" ? leftItems : rightItems;
    }
    function target(x, y, sourceSide) {
        const point = canvas.mapFromItem(preview, x, y);
        if (x < 0 || x >= width || y < bar.y || y >= bar.y + bar.height)
            return null;
        const midpoint = (leftRow.x + leftRow.width + rightRow.x) / 2;
        const side = point.x < midpoint ? "left" : "right";
        if (sourceSide && sourceSide !== side)
            return null;
        const row = side === "left" ? leftRow : rightRow;
        const next = row.next(point.x - row.x);
        return {
            side,
            before: next?.key || "",
            beforeId: next?.id || ""
        };
    }
    function openMenu(entry, item, x, y) {
        const p = item.mapToItem(preview, x, y);
        context.entry = entry;
        context.popup(p.x, p.y);
    }
    // The screen's window under the bar; Skyline shows its wallpaper instead.
    Rectangle {
        visible: !preview.skyline
        x: 20
        y: 22
        width: parent.width * .25
        height: 28
        radius: DesktopStyle.i3 ? 0 : 4
        color: Theme.alpha(Theme.surface, .6)
    }
    Item {
        id: stage
        anchors.fill: parent
        // Rounds the corners of the wallpaper.
        layer.enabled: preview.skyline
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: corners
            maskThresholdMin: .5
            maskSpreadAtMin: 1
        }
        Loader {
            anchors.fill: parent
            active: preview.skyline
            source: active ? "../modules/bar/BarPreviewBackdrop.qml" : ""
            onLoaded: {
                item.output = Qt.binding(() => preview.output);
                item.ratio = Qt.binding(() => preview.ratio);
                item.zoom = Qt.binding(() => canvas.scale);
                item.plan = Qt.binding(() => preview.inkPlan);
                item.editing = Qt.binding(() => BarLayout.unlocked);
            }
        }
        // Where a control can be dropped. The Skyline bar is thinner than this.
        Rectangle {
            id: bar
            width: parent.width
            height: 32
            y: DesktopStyle.bottom ? parent.height - height : 0
            color: preview.skyline ? "transparent" : Appearance.bar
            radius: DesktopStyle.i3 ? 0 : 4
            clip: true
            MouseArea {
                id: backgroundMouse
                anchors.fill: parent
                acceptedButtons: Qt.RightButton
                onClicked: event => preview.openMenu(null, backgroundMouse, event.x, event.y)
            }
            BarInkLayer {
                id: canvas
                width: Math.max(bar.width, leftRow.implicitWidth + rightRow.implicitWidth + (preview.skyline ? 40 : 24))
                height: preview.skyline ? Appearance.barHeight : 32
                scale: bar.width / width
                transformOrigin: Item.TopLeft
                flip: preview.inkPlan.flip ? 1 : 0

                Repeater {
                    model: preview.islands ? [leftRow, rightRow] : []
                    Loader {
                        required property var modelData
                        Component.onCompleted: setSource("../modules/bar/BarIslands.qml", {surface: modelData})
                        onLoaded: item.islands = Qt.binding(() => modelData.islands)
                    }
                }
                SettingsBarPreviewRow {
                    preview: preview
                    output: preview.output
                    movingKey: preview.movingKey
                    skyline: preview.skyline
                    glazed: preview.islands
                    id: leftRow
                    x: preview.skyline ? 8 : 4
                    entries: preview.shownLeft
                    spacing: preview.skyline ? 8 : 2
                }
                SettingsBarPreviewRow {
                    preview: preview
                    output: preview.output
                    movingKey: preview.movingKey
                    skyline: preview.skyline
                    glazed: preview.islands
                    id: rightRow
                    x: parent.width - width - (preview.skyline ? 10 : 4)
                    entries: preview.shownRight
                    spacing: preview.skyline ? 6 : 2
                    columns: Appearance.barLook === "mix" && AppearanceSettings.systemStatsMode === "compact"
                }
            }
        }
    }
    Rectangle {
        id: corners
        anchors.fill: parent
        radius: preview.radius
        visible: false
        layer.enabled: preview.skyline
    }
    // Where a drag would land, over the wallpaper.
    Rectangle {
        visible: preview.skyline && preview.border.width > 0
        anchors.fill: parent
        radius: preview.radius
        color: "transparent"
        border.width: preview.border.width
        border.color: preview.border.color
    }
    Menu {
        id: context
        objectName:"preview-context-menu"
        property var entry: null
        popupType: Popup.Item
        width: 270
        padding: 6
        background: MenuSurface {
            legacyRadius: 12
            color: Appearance.panel
        }
        MenuItem {
            objectName:"preview-context-edit"
            text: BarLayout.unlocked ? Language.tr("Bloquear posición de los elementos", "Lock item positions") : Language.tr("Permitir mover los elementos", "Allow moving items")
            enabled: BarLayout.ready
            onTriggered: BarLayout.setUnlocked(!BarLayout.unlocked)
            contentItem: Text {
                text: parent.text
                color: Appearance.menuInk(parent.highlighted, Theme.text)
                font.family: Appearance.uiFont
                font.pixelSize: 12
            }
            background: Rectangle {
                radius: DesktopStyle.i3 ? 0 : 6
                color: Appearance.menuFill(parent.highlighted, parent.highlighted ? Appearance.hover : "transparent")
            }
        }
        MenuItem {
            objectName:"preview-context-remove"
            visible: !!context.entry?.id
            height: visible ? implicitHeight : 0
            text: Language.tr("Quitar de esta barra", "Remove from this bar")
            enabled: BarLayout.unlocked
            onTriggered: {
                const id = context.entry.id;
                Qt.callLater(() => ControlCenter.moveBarControl(preview.output, id, "", false));
            }
            contentItem: Text {
                text: parent.text
                color: Appearance.menuInk(parent.highlighted, Theme.text)
                font.family: Appearance.uiFont
                font.pixelSize: 12
            }
            background: Rectangle {
                radius: DesktopStyle.i3 ? 0 : 6
                color: Appearance.menuFill(parent.highlighted, parent.highlighted ? Appearance.hover : "transparent")
            }
        }
    }
}
