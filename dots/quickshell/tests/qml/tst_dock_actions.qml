import QtQuick
import QtTest
import "../../services/DockActions.js" as Actions

TestCase {
    name: "DockActions"
    readonly property var zen: ({id: "zen", startupClass: "zen", command: ["/x/gtk-browser.sh", "zen"], actions: [
        {id: "new-window", name: "Nueva ventana", command: ["/x/gtk-browser.sh", "zen"]},
        {id: "new-private-window", name: "Nueva ventana privada", command: ["/x/gtk-browser.sh", "zen", "--private-window"]},
        {id: "profilemanager", name: "Perfiles", command: ["/x/gtk-browser.sh", "zen", "--ProfileManager"]},
        {id: "empty", name: "Solo D-Bus", command: []}
    ]})

    function test_the_new_window_has_its_own_row_and_what_cannot_run_is_left_out() {
        compare(Actions.newWindow(zen).id, "new-window");
        compare(Actions.actions(zen).map(action => action.id), ["new-private-window", "profilemanager"]);
        compare(Actions.command(zen, Actions.find(zen, "new-private-window")), ["/x/gtk-browser.sh", "zen", "--private-window"]);
        compare(Actions.actions(null), []); compare(Actions.newWindow({actions: []}), null); compare(Actions.find(zen, "missing"), null);
    }
    function test_a_private_window_is_never_a_normal_one() {
        const same = program => ({command: [program], actions: [{id: "new-private-window", name: "New Private Window", command: [program]}]});
        const opera = same("opera-gx"), other = same("other");
        compare(Actions.command(opera, opera.actions[0]), ["opera-gx", "--private"]);
        compare(Actions.actions(opera).length, 1);
        compare(Actions.actions(other), []);
    }
    function test_icons() {
        compare(["new-private-window", "NewDocument", "News", "quit", "open-profile-manager", "Settings", "Library"].map(Actions.icon),
            ["domino_mask", "note_add", "arrow_right", "logout", "manage_accounts", "settings", "arrow_right"]);
    }
    function test_program_behind_wrappers() {
        compare(Actions.program(["env", "QT_QPA_PLATFORM=wayland;xcb", "/usr/bin/android-studio"]), "android-studio");
        compare(Actions.program(["/x/gtk-browser.sh", "zen"]), "zen"); compare(Actions.program(["/opt/zen/zen-bin"]), "zen");
        compare(Actions.program(["sh", "-c", "x"]), ""); compare(Actions.program(undefined), "");
    }
    function test_recent_files_of_the_application_that_opened_them() {
        const files = [
            {path: "/a.pdf", apps: [{name: "org.pwmt.zathura", exec: "zathura %u"}]},
            {path: "/b.zip", apps: [{name: "userapp-Zen-WGEFZ3", exec: "/opt/zen-browser-bin/zen-bin %u"}]},
            {path: "/c.txt", apps: [{name: "Firefox", exec: "'firefox %u'"}, {name: "zen", exec: "/x/gtk-browser.sh zen %u"}]},
            {path: "/d", apps: [{name: "", exec: "dolphin %f"}]},
            {path: "/e", apps: [{name: "", exec: "sh -c x"}]}
        ];
        const paths = (app, limit) => Actions.recentFiles(app, files, limit || 5).map(file => file.path);
        compare(paths(zen), ["/b.zip", "/c.txt"]); compare(paths(zen, 1), ["/b.zip"]);
        compare(paths({id: "org.kde.dolphin", command: ["dolphin"]}), ["/d"]);
        compare(paths({id: "x", command: ["sh", "-c", "y"]}), []); compare(paths(null), []);
    }
}
