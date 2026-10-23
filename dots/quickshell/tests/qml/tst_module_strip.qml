pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "../../widgets"

TestCase {
    id: testCase
    name: "HorizontalModuleStrip"
    visible: true
    width: 380
    height: 320
    when: windowShown
    property int clicks: 0

    property var outer
    property var strip
    Component {
        id: fixture
        Flickable {
            id: scrollContainer
            property alias moduleStrip: strip
            property alias languageTile: language
            width: 348
            height: 260
            contentHeight: 600
            HorizontalModuleStrip {
                id: strip
                width: scrollContainer.width
                indicatorColor: "white"
                modules: [
                    Grid {
                        columns: 2
                        spacing: 8
                        Repeater {
                            model: 6
                            Rectangle {
                                width: 164
                                height: 52
                                color: "grey"
                                MouseArea { anchors.fill: parent; onClicked: testCase.clicks++ }
                            }
                        }
                    },
                    Item {
                        implicitHeight: 52
                        Rectangle {
                            id: language
                            width: 164
                            height: 52
                            color: "blue"
                            MouseArea { anchors.fill: parent; onClicked: testCase.clicks++ }
                        }
                    }
                ]
            }
        }
    }

    function pageSettled(index) {
        return Math.abs(outer.languageTile.mapToItem(strip, 0, 0).x - (1 - index) * strip.width) < 1;
    }
    function init() {
        outer = createTemporaryObject(fixture, testCase);
        verify(outer);
        strip = outer.moduleStrip;
        waitForRendering(strip);
        tryVerify(() => pageSettled(0));
        clicks = 0;
    }
    function test_small_wheel_pages_without_scrolling_parent() {
        // Even a tiny wheel event selects the next complete page.
        mouseWheel(strip, 150, 75, 0, -1);
        compare(strip.currentIndex, 1);
        tryVerify(() => pageSettled(1), 500);
        compare(outer.contentY, 0);
        mouseClick(strip, 70, 25);
        compare(clicks, 1);
        mouseWheel(strip, 150, 75, 0, 1);
        compare(strip.currentIndex, 0);
        tryVerify(() => pageSettled(0), 500);
    }
    function test_horizontal_wheel_and_clamp() {
        mouseWheel(strip, 150, 75, -120, 0);
        compare(strip.currentIndex, 1);
        mouseWheel(strip, 150, 75, -120, 0);
        compare(strip.currentIndex, 1);
        tryVerify(() => pageSettled(1), 500);
        mouseWheel(strip, 150, 75, 120, 0);
        compare(strip.currentIndex, 0);
        tryVerify(() => pageSettled(0), 500);
    }
    function test_dots_select_pages() {
        compare(strip.count, 2);
        mouseClick(strip, strip.width / 2 + 9, strip.height - 7);
        compare(strip.currentIndex, 1);
        tryVerify(() => pageSettled(1), 500);
        mouseClick(strip, strip.width / 2 - 9, strip.height - 7);
        compare(strip.currentIndex, 0);
        tryVerify(() => pageSettled(0), 500);
    }
    function test_drag_keeps_tiles_clickable() {
        mouseDrag(strip, 300, 25, -260, 0, Qt.LeftButton, Qt.NoModifier, 20);
        tryCompare(strip, "currentIndex", 1);
        tryVerify(() => pageSettled(1));
        tryCompare(strip.children[0].contentItem, "moving", false);
        mouseClick(strip, 70, 25);
        compare(clicks, 1);
    }
}
