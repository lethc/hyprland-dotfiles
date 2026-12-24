pragma Singleton
import QtQuick

// The password field of this shell that has the keyboard, so that a recording that shows the
// keys leaves them out. A field sets itself here when it gets the focus.
QtObject {
    property Item field: null
    readonly property bool typing: !!field && field.activeFocus
}
