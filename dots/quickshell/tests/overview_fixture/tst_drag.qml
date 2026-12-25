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
    component TestWindow: QtObject {
        required property string address
        property string title: "Test window"
        property string workspace: "1"
        required property var lastIpcObject
    }
    readonly property var leftFrame: ({at: [0, 16], size: [198, 184]})
    readonly property var upperRightFrame: ({at: [202, 10], size: [198, 90]})
    property TestWindow modelWindow: TestWindow { address: "0xabc"; lastIpcObject: test.leftFrame }
    property TestWindow adjacentWindow: TestWindow { address: "0xdef"; lastIpcObject: test.upperRightFrame }
    property TestWindow lowerWindow: TestWindow { address: "0x9ab"; lastIpcObject: ({at: [202, 102], size: [198, 98]}) }
    property TestWindow otherWorkspaceWindow: TestWindow { address: "0x234"; workspace: "2"; lastIpcObject: ({at: [0, 0], size: [400, 200]}) }
    QtObject {
        id: controller
        property var barWindow: ({taskWorkspaceName: "1"})
        property bool busy: false
        property var matches: [test.adjacentWindow, test.lowerWindow, test.modelWindow, test.otherWorkspaceWindow]
        property string query: ""
        property var selectedWindow: null
        property var dragPayload: null
        property bool dragActive: false
        property var dragItem: proxy
        property var contentItem: test
        property var lastMove: null
        property var lastSwap: null
        property var activatedWindow: null
        function workspaceName(window) { return window.workspace; }
        function appName(window) { return "Test application"; }
        function icon(window) { return ""; }
        function windowAddress(window) { return window.address; }
        function selectWindow(window) { selectedWindow = window; }
        function payload(window) {
            return {address: window.address, expectedPid: 123, expectedWorkspace: window.workspace};
        }
        function prepareDrag(window, point) {
            dragPayload = payload(window);
            positionDrag(point);
        }
        function positionDrag(point) {
            proxy.x = point.x - proxy.width / 2;
            proxy.y = point.y - proxy.height / 2;
        }
        function finishDrag() { proxy.Drag.drop(); cancelDrag(); }
        function cancelDrag() { proxy.Drag.cancel(); dragActive = false; dragPayload = null; }
        function movePayload(payload, destination) { lastMove = {address: payload.address, workspace: destination}; }
        function swapPayload(source, target) { lastSwap = {source: source.address, target: target.address}; }
        property string listedWorkspace: ""
        function showWorkspaceList(name) { listedWorkspace = name; }
        property string activatedWorkspace: ""
        function activateWorkspace(name) { activatedWorkspace = name; }
        function activate(window) { activatedWindow = window; }
        readonly property bool menuOpen: tileMenu.opened
        property var closedWindow: null
        function closeWindow(window) { closedWindow = window; }
        function openMenu(window, point) { selectWindow(window); tileMenu.open(window, point); }
    }
    Flickable {
        id: overview
        width: parent.width
        height: 200
        contentWidth: width
        contentHeight: 320
        WorkspaceCard { id: sourceCard; x: 0; y: 20; width: 300; height: 180; controller: controller; record: ({name: "1", label: "One", count: 3}); monitor: ({x: 0, y: 0, width: 400, height: 200}) }
        WorkspaceCard { id: targetCard; x: 320; y: 20; width: 300; height: 180; controller: controller; record: ({name: "2", label: "Two", count: 1}) }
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
    WindowTileMenu { id: tileMenu; controller: controller; z: 90 }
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
    function findTile(item, window = test.modelWindow) {
        if (item.windowData?.address === window.address) return item;
        for (const child of item.children || []) {
            const found = findTile(child, window);
            if (found) return found;
        }
        return null;
    }
    function init() {
        controller.lastMove = null;
        controller.lastSwap = null;
        controller.activatedWindow = null;
        controller.selectedWindow = null;
        controller.closedWindow = null;
        tileMenu.close();
        controller.cancelDrag();
        overview.contentY = 0;
        test.modelWindow.lastIpcObject = test.leftFrame;
        test.adjacentWindow.lastIpcObject = test.upperRightFrame;
    }
    function test_preview_tracks_layout_after_ipc_refresh() {
        const left = findTile(sourceCard);
        const upper = findTile(sourceCard, test.adjacentWindow);
        const lower = findTile(sourceCard, test.lowerWindow);
        verify(left.x < upper.x);
        verify(Math.abs(upper.x - lower.x) < 1);
        verify(upper.y < lower.y);
        verify(left.height > upper.height);
        const initialLeft = Qt.rect(left.x, left.y, left.width, left.height);
        const initialUpper = Qt.rect(upper.x, upper.y, upper.width, upper.height);
        const initialLower = Qt.rect(lower.x, lower.y, lower.width, lower.height);

        test.modelWindow.lastIpcObject = test.upperRightFrame;
        test.adjacentWindow.lastIpcObject = test.leftFrame;

        tryCompare(left, "x", initialUpper.x);
        compare(Qt.rect(left.x, left.y, left.width, left.height), initialUpper);
        compare(Qt.rect(upper.x, upper.y, upper.width, upper.height), initialLeft);
        compare(Qt.rect(lower.x, lower.y, lower.width, lower.height), initialLower);
        compare(findTile(sourceCard), left);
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
    function test_single_click_on_workspace_card_switches_to_it() {
        controller.activatedWorkspace = "";
        // The empty strip of the card, away from the window tiles and the list button.
        mouseClick(targetCard, targetCard.width / 2, targetCard.height - 6, Qt.LeftButton);
        compare(controller.activatedWorkspace, "2");
    }
    Component { id: stacked; TestWindow { workspace: "2"; lastIpcObject: null } }
    function test_every_overlapping_window_can_be_reached() {
        const all = controller.matches;
        const make = count => Array.from({length: count}, (_, i) => stacked.createObject(test, {address: "0x9" + i, lastIpcObject: {at: [40 + i * 12, 30 + i * 8], size: [280, 140], floating: true, focusHistoryID: i}}));
        const three = make(3);
        controller.matches = three;
        for (const window of three) {
            const tile = findTile(targetCard, window);
            controller.activatedWindow = null;
            mouseClick(tile, tile.width / 2, tile.height / 2, Qt.LeftButton);
            compare(controller.activatedWindow, window);
            rightClick(tile);
            compare(tileMenu.windowData, window);
            tileMenu.close();
        }
        const more = findChild(targetCard, "more-windows");
        verify(!more.visible);
        controller.matches = make(8);
        compare(targetCard.shown, 5);
        compare(targetCard.hiddenCount, 3);
        verify(more.visible);
        mouseClick(more, more.width / 2, more.height / 2, Qt.LeftButton);
        compare(controller.listedWorkspace, "2");
        controller.matches = all;
    }
    function rightClick(tile) {
        mouseClick(tile, tile.width / 2, tile.height / 2, Qt.RightButton);
    }
    function choose(icon) {
        const option = findChild(tileMenu, "option-" + icon);
        verify(option !== null);
        mouseClick(option, option.width / 2, option.height / 2, Qt.LeftButton);
    }
    function test_right_click_opens_a_menu_on_the_window() {
        const tile = findTile(sourceCard);
        rightClick(tile);
        compare(tileMenu.windowData, test.modelWindow);
        compare(controller.selectedWindow, test.modelWindow);
        const corner = tile.mapToItem(test, tile.width / 2, tile.height / 2);
        verify(Math.abs(tileMenu.surface.x - corner.x) <= 1);
        verify(tileMenu.surface.y <= corner.y && tileMenu.surface.y + tileMenu.surface.height <= test.height);
        compare(controller.activatedWindow, null);
        compare(controller.closedWindow, null);
    }
    function test_menu_opens_or_closes_the_window() {
        rightClick(findTile(sourceCard));
        choose("open_in_new");
        compare(controller.activatedWindow, test.modelWindow);
        compare(controller.closedWindow, null);
        verify(!tileMenu.opened);
        controller.activatedWindow = null;
        rightClick(listTile);
        choose("close");
        compare(controller.closedWindow, test.modelWindow);
        compare(controller.activatedWindow, null);
        verify(!tileMenu.opened);
    }
    function test_click_outside_only_dismisses_the_menu() {
        rightClick(findTile(sourceCard));
        const other = findTile(targetCard, test.otherWorkspaceWindow);
        mouseClick(other, other.width - 4, 4, Qt.LeftButton);
        verify(!tileMenu.opened);
        compare(controller.activatedWindow, null);
        rightClick(findTile(sourceCard));
        rightClick(other);
        compare(tileMenu.windowData, test.otherWorkspaceWindow);
    }
    function test_press_and_hold_then_drag_to_other_workspace() {
        const tile = findTile(sourceCard);
        pressForDrag(tile);
        compare(controller.activatedWindow, null);
        const target = findTile(targetCard, test.otherWorkspaceWindow);
        const point = target.mapToItem(tile, target.width / 2, target.height / 2);
        mouseMove(tile, point.x, point.y);
        tryCompare(targetCard, "acceptsMove", true);
        compare(target.swapTarget, false);
        mouseRelease(tile, point.x, point.y, Qt.LeftButton);
        tryVerify(() => controller.lastMove !== null, 1000);
        compare(controller.lastMove.address, "0xabc");
        compare(controller.lastMove.workspace, "2");
        compare(controller.lastSwap, null);
        compare(controller.activatedWindow, null);
        compare(controller.dragActive, false);
        compare(overview.contentY, 0);
    }
    function test_hold_and_drop_on_adjacent_window_swaps() {
        const tile = findTile(sourceCard);
        const target = findTile(sourceCard, test.adjacentWindow);
        verify(tile.x < target.x);
        pressForDrag(tile);
        const point = target.mapToItem(tile, target.width / 2, target.height / 2);
        mouseMove(tile, point.x, point.y);
        tryCompare(target, "swapTarget", true);
        mouseRelease(tile, point.x, point.y, Qt.LeftButton);
        tryVerify(() => controller.lastSwap !== null, 1000);
        compare(controller.lastSwap, {source: "0xabc", target: "0xdef"});
        compare(controller.lastMove, null);
        compare(controller.activatedWindow, null);
    }
    function test_drop_on_same_card_background_does_not_move() {
        const tile = findTile(sourceCard);
        pressForDrag(tile);
        const point = sourceCard.mapToItem(tile, 40, 15);
        mouseMove(tile, point.x, point.y);
        mouseRelease(tile, point.x, point.y, Qt.LeftButton);
        wait(0);
        compare(controller.lastSwap, null);
        compare(controller.lastMove, null);
        compare(controller.activatedWindow, null);
    }
    function test_hold_and_release_on_source_does_not_activate_or_move() {
        const tile = findTile(sourceCard);
        pressForDrag(tile);
        mouseRelease(tile, tile.width / 2, tile.height / 2, Qt.LeftButton);
        compare(controller.dragActive, false);
        compare(controller.activatedWindow, null);
        compare(controller.lastMove, null);
        compare(controller.lastSwap, null);
    }
    function test_moving_starts_the_drag_without_holding() {
        const tile = findTile(sourceCard), x = tile.width / 2, y = tile.height / 2;
        mousePress(tile, x, y, Qt.LeftButton);
        mouseMove(tile, x + 10, y, -1, Qt.LeftButton);
        // At once: well before a press counts as held.
        compare(controller.dragActive, true);
        const target = findTile(targetCard, test.otherWorkspaceWindow);
        const point = target.mapToItem(tile, target.width / 2, target.height / 2);
        mouseMove(tile, point.x, point.y, -1, Qt.LeftButton);
        // Let go in the same instant, as a quick flick does.
        mouseRelease(tile, point.x, point.y, Qt.LeftButton);
        tryVerify(() => controller.lastMove !== null, 1000);
        compare(controller.lastMove, {address: "0xabc", workspace: "2"});
        compare(controller.activatedWindow, null);
        compare(controller.dragActive, false);
    }
    function test_a_click_that_trembles_is_still_a_click() {
        const tile = findTile(sourceCard), x = tile.width / 2, y = tile.height / 2;
        mousePress(tile, x, y, Qt.LeftButton);
        mouseMove(tile, x + 4, y + 3, -1, Qt.LeftButton);
        compare(controller.dragActive, false);
        mouseRelease(tile, x + 4, y + 3, Qt.LeftButton);
        compare(controller.activatedWindow, test.modelWindow);
        compare(controller.lastMove, null);
    }
    function test_nothing_is_lifted_in_the_list_with_the_right_button_or_while_busy() {
        const tile = findTile(sourceCard);
        mouseDrag(listTile, 20, 16, 40, 0, Qt.LeftButton);
        compare(controller.dragPayload, null);
        mousePress(tile, 20, 20, Qt.RightButton);
        mouseMove(tile, 40, 20, -1, Qt.RightButton);
        compare(controller.dragActive, false);
        mouseRelease(tile, 40, 20, Qt.RightButton);
        tileMenu.close();
        controller.activatedWindow = null;
        controller.busy = true;
        mousePress(tile, 20, 20, Qt.LeftButton);
        mouseMove(tile, 40, 20, -1, Qt.LeftButton);
        compare(controller.dragActive, false);
        controller.busy = false;
        mouseRelease(tile, 40, 20, Qt.LeftButton);
        compare(controller.activatedWindow, null);
        compare(controller.lastMove, null);
    }
    function test_list_click_activates_window() {
        mouseClick(listTile, listTile.width / 2, listTile.height / 2, Qt.LeftButton);
        compare(controller.activatedWindow, test.modelWindow);
        compare(controller.dragActive, false);
    }
}
