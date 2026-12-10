pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import QtQuick
import "../core"

// The account's profile picture in a circle; set `current` while its panel is
// open so a picture changed in Settings is picked up.
ClippingRectangle {
    id: avatar
    property bool current: false
    readonly property string userName: Quickshell.env("USER") || ""
    property string loaded: ""
    radius: DesktopStyle.i3 ? 0 : width / 2
    color: Appearance.control
    function refresh() {
        if (!helper.running)
            helper.running = true;
    }
    function accept(data) {
        // The file keeps its name when it changes, so compare its time too.
        const key = data.path + "@" + data.stamp;
        if (key === loaded)
            return;
        loaded = key;
        image.source = "";
        image.source = "file://" + encodeURI(data.path).replace(/#/g, "%23").replace(/\?/g, "%3F");
    }
    onCurrentChanged: if (current) refresh()
    Component.onCompleted: if (current) refresh()
    Process {
        id: helper
        command: ["python3", Quickshell.shellPath("scripts/profile-picture.py"), "status"]
        stdout: StdioCollector {
            onStreamFinished: {
                try { avatar.accept(JSON.parse(this.text)); } catch (e) {}
            }
        }
    }
    Image {
        id: image
        anchors.fill: parent
        sourceSize: Qt.size(128, 128)
        fillMode: Image.PreserveAspectCrop
        cache: false
        asynchronous: true
    }
}
