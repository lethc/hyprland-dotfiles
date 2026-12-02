import QtQuick

// Shows the "working" pointer over its parent while something loads.
// It takes no clicks or hover, so everything underneath keeps working;
// it only sits on top so its cursor wins over the controls' own.
MouseArea {
    property bool busy: false

    anchors.fill: parent
    z: 100000
    acceptedButtons: Qt.NoButton
    hoverEnabled: false
    // Resetting (undefined) hands the pointer back to whatever is underneath.
    cursorShape: busy ? Qt.BusyCursor : undefined
}
