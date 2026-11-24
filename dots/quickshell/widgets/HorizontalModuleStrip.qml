pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"

// Page whole groups instead of slowly scrolling individual wheel pixels.
Item {
    id: strip

    property alias modules: pages.contentData
    property alias currentIndex: pages.currentIndex
    readonly property int count: pages.count
    required property color indicatorColor

    implicitHeight: Math.max(0, ...pages.contentChildren.map(page => page.implicitHeight)) + 14

    function advance(delta) {
        if (delta)
            pages.setCurrentIndex(Math.max(0, Math.min(pages.count - 1, pages.currentIndex + (delta < 0 ? 1 : -1))));
    }

    SwipeView {
        id: pages
        anchors.fill: parent
        anchors.bottomMargin: 14
        clip: true

        contentItem: ListView {
            model: pages.contentModel
            interactive: pages.interactive
            currentIndex: pages.currentIndex
            orientation: Qt.Horizontal
            snapMode: ListView.SnapOneItem
            boundsBehavior: Flickable.StopAtBounds
            highlightRangeMode: ListView.StrictlyEnforceRange
            preferredHighlightBegin: 0
            preferredHighlightEnd: 0
            highlightMoveDuration: 160
            maximumFlickVelocity: 4 * width
        }

        WheelHandler {
            parent: pages.contentItem
            target: null
            orientation: Qt.Horizontal
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                strip.advance(event.pixelDelta.x || event.angleDelta.x);
                event.accepted = true;
            }
        }
        WheelHandler {
            parent: pages.contentItem
            target: null
            orientation: Qt.Vertical
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                strip.advance(event.pixelDelta.y || event.angleDelta.y);
                event.accepted = true;
            }
        }
    }

    Row {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        visible: pages.count > 1

        Repeater {
            model: pages.count
            Item {
                required property int index
                width: 18
                height: 14
                Rectangle {
                    anchors.centerIn: parent
                    width: 5
                    height: 5
                    radius: DesktopStyle.i3 ? 0 : 2.5
                    color: strip.indicatorColor
                    opacity: pages.currentIndex === parent.index ? 0.9 : 0.3
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: pages.setCurrentIndex(parent.index)
                }
            }
        }
    }
}
