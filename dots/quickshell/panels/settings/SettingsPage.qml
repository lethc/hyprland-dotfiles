pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../../core"

// Scrolling column for one settings page; children stack with even spacing.
ScrollView {
    id: page
    default property alias content: column.data
    clip: true
    contentWidth: availableWidth
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
    Column {
        id: column
        x: 2
        width: page.availableWidth - 4
        spacing: 22
        bottomPadding: 24
    }
}
