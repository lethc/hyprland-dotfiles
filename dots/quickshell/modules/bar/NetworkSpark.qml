pragma ComponentBehavior: Bound
import QtQuick
import "../../core"

// The last readings of the network: downloads up from the middle, uploads down.
Item {
    id: spark

    property var download: []
    property var upload: []
    readonly property int count: 12
    readonly property var recentDownload: download.slice(-count)
    readonly property var recentUpload: upload.slice(-count)
    // Under 100 Kbps nothing reaches the top: the noise of an idle connection stays low.
    readonly property real peak: Math.max(100000, ...recentDownload, ...recentUpload)

    // By its square root, so that a big download does not flatten the rest. A missing reading
    // is a gap, and none at all a line of dots.
    function heightOf(samples, index) {
        const value = samples[index - (count - samples.length)];
        return value === null || value === undefined ? 0 : Math.max(1, Math.round(7 * Math.sqrt(value / peak)));
    }

    implicitWidth: count * 3 - 1
    implicitHeight: 15

    Repeater {
        model: spark.count * 2

        Rectangle {
            required property int index
            readonly property bool up: index >= spark.count

            x: (index % spark.count) * 3
            y: up ? 8 : 7 - height
            width: 2
            height: spark.heightOf(up ? spark.recentUpload : spark.recentDownload, index % spark.count)
            color: up ? Theme.muted : Theme.text
        }
    }
}
