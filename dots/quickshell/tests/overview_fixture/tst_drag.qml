pragma ComponentBehavior: Bound
import QtQuick
import QtTest
import "panels"
TestCase {
    id: test
    name: "WorkspaceWindowDrag"
    width: 640
    height: 240
    visible: true
    when: windowShown
    property var modelWindow: ({address: "0xabc", title: "Test window", workspace: "1"})
    QtObject {
        id: controller
        property var barWindow: ({taskWorkspaceName: "1"})
        property bool busy: false
        property var matches: [test.modelWindow]
        property string query: ""
        property string destinationName: "1"
        property var selectedWindow: null
        property var dragPayload: null
        property bool dragActive: false
        property var dragItem: proxy
        property var contentItem: test
        property var lastMove: null
        property var activatedWindow: null
        function workspaceName(window) { return window.workspace; }
        function appName(window) { return "Test application"; }
        function icon(window) { return ""; }
        function windowAddress(window) { return window.address; }
        function selectWindow(window) { selectedWindow = window; }
        function prepareDrag(window, point) {
            dragPayload = {address: window.address, expectedPid: 123, expectedWorkspace: window.workspace};
            positionDrag(point);
        }
        function positionDrag(point) {
            proxy.x = point.x - proxy.width / 2;
            proxy.y = point.y - proxy.height / 2;
        }
        function finishDrag() { proxy.Drag.drop(); cancelDrag(); }
        function cancelDrag() { proxy.Drag.cancel(); dragActive = false; dragPayload = null; }
        function movePayload(payload, destination) { lastMove = {address: payload.address, workspace: destination}; }
        function showWorkspaceList(name) {}
        function activateWorkspace(name) {}
        function activate(window) { activatedWindow = window; }
    }
    Flickable {
        id: overview
        width: parent.width
        height: 200
        contentWidth: width
        contentHeight: 320
        WorkspaceCard { id: sourceCard; x: 0; y: 20; width: 300; height: 180; controller: controller; record: ({name: "1", label: "One", count: 1}) }
        WorkspaceCard { id: targetCard; x: 320; y: 20; width: 300; height: 180; controller: controller; record: ({name: "2", label: "Two", count: 0}) }
    }
    OverviewWindowTile {
        id: listTile
        y: 207
        width: 300
        height: 33
        controller: controller
        windowData: test.modelWindow
        listMode: true
    }
    Rectangle {
        id: proxy
        property var payload: controller.dragPayload
        width: 62; height: 54
        z: 100
        visible: controller.dragActive
        Drag.active: controller.dragActive
        Drag.source: proxy
        Drag.keys: ["workspace-window"]
        Drag.hotSpot.x: width / 2
        Drag.hotSpot.y: height / 2
        Drag.supportedActions: Qt.MoveAction
        Drag.proposedAction: Qt.MoveAction
    }
    function findTile(item) {
        if (item.windowData !== undefined) return item;
        for (const child of item.children || []) {
            const found = findTile(child);
            if (found) return found;
        }
        return null;
    }
    function init() {
        controller.lastMove = null;
        controller.activatedWindow = null;
        controller.selectedWindow = null;
        controller.cancelDrag();
        overview.contentY = 0;
    }
    function pressForDrag(tile) {
        mousePress(tile, tile.width / 2, tile.height / 2, Qt.LeftButton);
        tryCompare(controller, "dragActive", true);
    }
    function test_single_click_activates_window() {
        const tile = findTile(sourceCard);
        verify(tile !== null);
        mouseClick(tile, tile.width / 2, tile.height / 2, Qt.LeftButton);
        compare(controller.activatedWindow, test.modelWindow);
        compare(controller.lastMove, null);
    }
    function test_right_click_selects_for_move_button() {
        const tile = findTile(sourceCard);
        mouseClick(tile, tile.width / 2, tile.height / 2, Qt.RightButton);
        compare(controller.selectedWindow, test.modelWindow);
        compare(controller.activatedWindow, null);
        compare(controller.lastMove, null);
    }
    function test_press_and_hold_then_drag_to_other_workspace() {
        const tile = findTile(sourceCard);
        pressForDrag(tile);
        compare(controller.activatedWindow, null);
        const x = tile.width / 2, y = tile.height / 2;
        mouseMove(tile, x + 180, y - 25);
        mouseMove(tile, x + 320, y);
        mouseRelease(tile, x + 320, y, Qt.LeftButton);
        tryVerify(() => controller.lastMove !== null, 1000);
        compare(controller.lastMove.address, "0xabc");
        compare(controller.lastMove.workspace, "2");
        compare(controller.activatedWindow, null);
        compare(controller.dragActive, false);
        compare(overview.contentY, 0);
    }
    function test_hold_and_release_on_source_does_not_activate_or_move() {
        const tile = findTile(sourceCard);
        pressForDrag(tile);
        mouseRelease(tile, tile.width / 2, tile.height / 2, Qt.LeftButton);
        compare(controller.dragActive, false);
        compare(controller.activatedWindow, null);
        compare(controller.lastMove, null);
    }
    function test_movement_before_hold_does_not_activate_or_move() {
        const tile = findTile(sourceCard);
        mouseDrag(tile, tile.width / 2, tile.height / 2, 30, 0, Qt.LeftButton);
        compare(controller.dragActive, false);
        compare(controller.activatedWindow, null);
        compare(controller.lastMove, null);
    }
    function test_list_click_activates_window() {
        mouseClick(listTile, listTile.width / 2, listTile.height / 2, Qt.LeftButton);
        compare(controller.activatedWindow, test.modelWindow);
        compare(controller.dragActive, false);
    }
}
