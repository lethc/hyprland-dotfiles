pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"
import "../core/ControlLayout.js" as Layout

Item {
    id: tile
    required property string controlId
    property var info: ({})
    property string shape: "circle"
    property bool editing: false
    property bool dragEnabled: true
    property bool previewOnly: false
    readonly property bool deepinFace: DesktopStyle.deepin && !editing && !previewOnly && !ghost && !info.avatar
    property bool ghost: false
    property bool geometryReady: false
    readonly property bool animateGeometry: geometryReady && visible && !previewOnly && !ghost
    Component.onCompleted: Qt.callLater(() => geometryReady = true)
    Behavior on width {
        enabled: tile.animateGeometry
        NumberAnimation {
            duration: 220
            easing.type: Easing.OutCubic
        }
    }
    Behavior on height {
        enabled: tile.animateGeometry
        NumberAnimation {
            duration: 220
            easing.type: Easing.OutCubic
        }
    }
    property string dragSource: "panel"
    signal triggered
    signal detailsRequested
    signal menuRequested
    signal valueCommitted(real value)
    signal mediaCommand(string command)
    signal resizeRequested(string shape)
    signal removed
    signal dragBegin(var item, real x, real y)
    signal dragMove(var item, real x, real y)
    signal dragCanceled
    signal dragEnd(var item, real x, real y)
    readonly property bool circle: shape === "circle"
    readonly property bool appSquare: shape === "square" && info.kind === "app"
    opacity: !ghost && ControlCenter.drag?.id === controlId ? .3 : 1
    Accessible.name: info.name || controlId
    Accessible.role: Accessible.Button
    Item {
        anchors.fill: parent
        visible: !tile.deepinFace
        Rectangle {
            id: material
            objectName: "control-material"
            anchors.fill: parent
            property real roundness: tile.shape === "square" ? 0 : 1
            radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 4 : Math.min(width, height) / 2 * roundness + Math.min(20, Math.min(width, height) / 2) * (1 - roundness))
            Behavior on roundness {
                enabled: tile.animateGeometry
                NumberAnimation {
                    duration: 220
                    easing.type: Easing.OutCubic
                }
            }
            // Always keep the neutral glass beneath the tint, so active controls
            // remain readable over bright wallpapers as well as dark ones.
            color: Appearance.panel
            SurfaceEdge {
                anchors.fill: parent
                radius: material.radius
            }
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: Appearance.selection
                visible: !!tile.info.active
            }
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: Appearance.hover
                opacity: hover.hovered && !tile.editing ? .5 : 0
            }
        }
        HoverHandler {
            id: hover
        }
        ControlToolTip {
            parent: tile
            objectName: "control-tooltip"
            visible: hover.hovered && !tile.editing && !tile.ghost && !detailsHandle.hovered
            text: (tile.info.name || tile.controlId) + (tile.info.subtitle ? "\n" + tile.info.subtitle : "")
        }
        MouseArea {
            anchors.fill: parent
            enabled: !tile.editing && !tile.previewOnly
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: event => {
                if (event.button === Qt.RightButton)
                    tile.menuRequested();
                else
                    tile.triggered();
            }
        }
        Loader {
            anchors.fill: parent
            active: !!tile.info.avatar
            // By URL: the picture needs Quickshell, which other controls do not.
            source: active ? "AccountFace.qml" : ""
            onLoaded: {
                item.info = Qt.binding(() => tile.info);
                item.shape = Qt.binding(() => tile.shape);
            }
        }
        Image {
            id: appIcon
            objectName: "control-app-icon"
            width: tile.appSquare ? Math.min(56, tile.width - 24, tile.height - 24) : tile.circle ? 36 : 26
            height: width
            x: tile.circle || tile.appSquare || tile.previewOnly ? (parent.width - width) / 2 : 12
            y: tile.previewOnly && tile.info.slider ? 8 : tile.circle || tile.previewOnly ? (parent.height - height) / 2 : tile.appSquare ? Math.max(12, (parent.height - 40 - height) / 2) : 12
            Behavior on x {
                enabled: tile.animateGeometry
                NumberAnimation {
                    duration: 220
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on y {
                enabled: tile.animateGeometry
                NumberAnimation {
                    duration: 220
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on width {
                enabled: tile.animateGeometry
                NumberAnimation {
                    duration: 220
                    easing.type: Easing.OutCubic
                }
            }
            source: tile.info.iconSource || ""
            smooth: true
            mipmap: true
            fillMode: Image.PreserveAspectFit
            visible: source.toString().length > 0 && status === Image.Ready
        }
        Text {
            x: tile.circle || tile.previewOnly ? (parent.width - width) / 2 : 12
            y: tile.previewOnly && tile.info.slider ? 8 : tile.circle || tile.previewOnly ? (parent.height - height) / 2 : 12
            visible: !appIcon.visible && !tile.info.avatar
            Behavior on x {
                enabled: tile.animateGeometry
                NumberAnimation {
                    duration: 220
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on y {
                enabled: tile.animateGeometry
                NumberAnimation {
                    duration: 220
                    easing.type: Easing.OutCubic
                }
            }
            text: tile.info.kind === "app" ? "apps" : tile.info.icon || "widgets"
            color: tile.info.active ? Theme.accent : Theme.text
            font.family: "Material Symbols Rounded"
            font.pixelSize: tile.circle ? 28 : 24
        }
        Text {
            objectName: "control-title"
            x: tile.appSquare ? 8 : 44
            y: tile.appSquare ? Math.max(0, parent.height - 36) : 11
            height: tile.appSquare ? 28 : 18
            width: parent.width - x - (tile.info.details && !tile.appSquare ? 37 : 10)
            opacity: !tile.circle && !tile.previewOnly && !tile.info.avatar ? 1 : 0
            visible: opacity > 0
            Behavior on opacity {
                enabled: tile.animateGeometry
                NumberAnimation {
                    duration: 140
                }
            }
            wrapMode: tile.appSquare ? Text.Wrap : Text.NoWrap
            maximumLineCount: tile.appSquare ? 2 : 1
            clip: true
            text: tile.info.name || tile.controlId
            textFormat: Text.PlainText
            elide: Text.ElideRight
            horizontalAlignment: tile.appSquare ? Text.AlignHCenter : Text.AlignLeft
            color: Theme.text
            font.family: Appearance.uiFont
            font.pixelSize: 12
            font.bold: true
        }
        Text {
            x: tile.shape === "square" ? (cover.visible ? 72 : 14) : 44
            y: tile.shape === "square" ? 53 : 30
            width: parent.width - x - 12
            height: tile.shape === "square" ? 48 : 18
            opacity: !tile.circle && !tile.appSquare && !tile.info.slider && !tile.previewOnly && !tile.info.avatar ? 1 : 0
            visible: opacity > 0
            Behavior on opacity {
                enabled: tile.animateGeometry
                NumberAnimation {
                    duration: 140
                }
            }
            clip: true
            Behavior on x {
                enabled: tile.animateGeometry
                NumberAnimation {
                    duration: 220
                    easing.type: Easing.OutCubic
                }
            }
            Behavior on y {
                enabled: tile.animateGeometry
                NumberAnimation {
                    duration: 220
                    easing.type: Easing.OutCubic
                }
            }
            text: tile.info.subtitle || ""
            textFormat: Text.PlainText
            elide: Text.ElideRight
            wrapMode: tile.shape === "square" ? Text.Wrap : Text.NoWrap
            maximumLineCount: 2
            color: Theme.muted
            font.family: Appearance.uiFont
            font.pixelSize: 11
        }
        Image {
            id: cover
            x: 14
            y: 48
            width: 48
            height: 48
            visible: !tile.previewOnly && tile.shape === "square" && !!tile.info.media && source.toString().length > 0 && status === Image.Ready
            source: tile.info.artwork || ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
        Text {
            anchors.centerIn: parent
            visible: !tile.previewOnly && tile.shape === "square" && !!tile.info.slider
            text: Math.round(level.pressed ? level.value : tile.info.value || 0) + "%"
            color: Theme.text
            font.family: Appearance.uiFont
            font.pixelSize: 26
            font.bold: true
        }
        Slider {
            id: level
            objectName: "control-level"
            x: 12
            y: parent.height - 31
            width: parent.width - 24
            height: 24
            visible: !tile.circle && !!tile.info.slider
            enabled: !tile.editing && !tile.previewOnly && tile.info.enabled !== false
            from: tile.info.minimum || 0
            to: 100
            stepSize: 1
            Binding {
                target: level
                property: "value"
                value: tile.info.value || 0
                when: !level.pressed
            }
            onMoved: if (!pressed)
                tile.valueCommitted(value)
            onPressedChanged: if (!pressed)
                tile.valueCommitted(value)
            background: Rectangle {
                x: level.leftPadding
                y: (level.height - height) / 2
                width: level.availableWidth
                height: 6
                radius: DesktopStyle.i3 ? 0 : 3
                color: Appearance.hover
                Rectangle {
                    width: parent.width * level.visualPosition
                    height: parent.height
                    radius: DesktopStyle.i3 ? 0 : 3
                    color: Theme.accent
                }
            }
            handle: Rectangle {
                x: level.leftPadding + level.visualPosition * (level.availableWidth - width)
                y: (level.height - height) / 2
                width: 14
                height: 14
                radius: DesktopStyle.i3 ? 0 : 7
                color: Theme.text
            }
        }
        Row {
            id: mediaButtons
            visible: !tile.previewOnly && tile.shape === "square" && !!tile.info.media
            anchors.horizontalCenter: parent.horizontalCenter
            y: parent.height - 42
            spacing: 6
            Repeater {
                model: ["previous", tile.info.playing ? "pause" : "play", "next"]
                ChoiceChip {
                    required property string modelData
                    width: 34
                    height: 28
                    enabled: !tile.editing && !tile.previewOnly && tile.info.enabled !== false && (modelData === "previous" ? tile.info.canPrevious !== false : modelData === "next" ? tile.info.canNext !== false : tile.info.canToggle !== false)
                    contentItem: Text {
                        text: modelData === "previous" ? "skip_previous" : modelData === "next" ? "skip_next" : modelData === "pause" ? "pause" : "play_arrow"
                        font.family: "Material Symbols Rounded"
                        font.pixelSize: 21
                        color: Theme.text
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                    onClicked: tile.mediaCommand(modelData)
                }
            }
        }
        ControlHandle {
            id: detailsHandle
            objectName: "control-details"
            x: parent.width - 29
            y: 6
            width: 24
            height: 24
            symbol: "chevron_right"
            hint: Language.tr("Abrir control", "Open control")
            visible: !tile.circle && !!tile.info.details && !tile.editing && !tile.previewOnly
            onClicked: tile.detailsRequested()
        }
    }
    Loader {
        id: deepinLoader
        anchors.fill: parent
        active: tile.deepinFace
        sourceComponent: DeepinControlFace {
            info: tile.info
            shape: tile.shape
            onTriggered: tile.triggered()
            onDetailsRequested: tile.detailsRequested()
            onValueCommitted: value => tile.valueCommitted(value)
            onMediaCommand: command => tile.mediaCommand(command)
        }
    }
    DragHandler {
        id: mover
        target: null
        enabled: tile.dragEnabled && !tile.ghost && (!deepinLoader.item || !deepinLoader.item.busy) && (active || (!level.pressed && !detailsHandle.down && !removeHandle.down && !resizer.pressed && !mediaButtons.children.some(child => child.down === true)))
        acceptedButtons: Qt.LeftButton
        acceptedModifiers: Qt.KeyboardModifierMask
        dragThreshold: 8
        grabPermissions: PointerHandler.CanTakeOverFromItems | PointerHandler.CanTakeOverFromHandlersOfDifferentType
        cursorShape: active ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        property bool ownsDrag: false
        property int token: -1
        onActiveChanged: {
            if (active) {
                ownsDrag = true;
                tile.dragBegin(tile, centroid.position.x, centroid.position.y);
                token = ControlCenter.drag?.token ?? -1;
            } else if (ownsDrag) {
                ownsDrag = false;
                tile.dragEnd(tile, centroid.position.x, centroid.position.y);
            }
        }
        onCentroidChanged: if (active)
            tile.dragMove(tile, centroid.position.x, centroid.position.y)
        onCanceled: {
            tile.dragCanceled();
            ownsDrag = false;
            if (ControlCenter.drag?.token === token)
                ControlCenter.cancelDrag("control pointer grab cancelled");
        }
    }
    MouseArea {
        id: editor
        anchors.fill: parent
        visible: tile.editing || tile.previewOnly
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: tile.dragEnabled ? Qt.OpenHandCursor : Qt.PointingHandCursor
        onClicked: tile.menuRequested()
    }
    MouseArea {
        id: resizer
        preventStealing: true
        x: parent.width - 24
        y: parent.height - 24
        width: 24
        height: 24
        visible: tile.editing && !tile.previewOnly
        cursorShape: Qt.SizeFDiagCursor
        property point start
        property string pending: ""
        onPressed: event => {
            start = mapToItem(null, event.x, event.y);
            pending = tile.shape;
        }
        onPositionChanged: event => {
            if (!pressed)
                return;
            const p = mapToItem(null, event.x, event.y);
            const unit = tile.shape === "circle" ? tile.width : tile.shape === "wide" ? (tile.width - 24) / 4 : tile.shape === "triple" ? (tile.width - 16) / 3 : (tile.width - 8) / 2;
            pending = Layout.resizeShape(tile.width + p.x - start.x, tile.height + p.y - start.y, unit);
        }
        onReleased: {
            const next = pending;
            Qt.callLater(() => tile.resizeRequested(next));
        }
        onCanceled: pending = ""
        Rectangle {
            objectName: "control-resize-material"
            anchors.fill: parent
            radius: DesktopStyle.i3 ? 0 : (width / 2)
            color: Theme.alpha(resizer.pressed ? Theme.surface : Theme.surfaceAlt, 1)
            SurfaceEdge {
                anchors.fill: parent
                radius: parent.radius
                strength: .8
            }
        }
        Text {
            anchors.centerIn: parent
            text: "open_in_full"
            font.family: "Material Symbols Rounded"
            font.pixelSize: 14
            color: Theme.text
        }
        ControlToolTip {
            parent: resizer
            visible: resizer.pressed
            text: ({
                    circle: Language.tr("Círculo", "Circle"),
                    square: Language.tr("Cuadrado", "Square"),
                    pill: Language.tr("Pastilla", "Pill"),
                    triple: Language.tr("Pastilla de tres", "Three-wide pill"),
                    wide: Language.tr("Pastilla ancha", "Wide pill")
                })[resizer.pending] || ""
        }
    }
    ControlHandle {
        id: removeHandle
        objectName: "control-remove"
        x: parent.width - 26
        y: 2
        width: 24
        height: 24
        symbol: "remove"
        hint: Language.tr("Guardar en la galería", "Store in gallery")
        visible: tile.editing && !tile.previewOnly
        onClicked: tile.removed()
    }
}
