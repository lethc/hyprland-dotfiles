pragma ComponentBehavior: Bound
pragma Singleton
import QtQuick
QtObject {
 property color text: "white"
 property color muted: "gray"
 property color accent: "blue"
 function alpha(color, opacity) { return Qt.rgba(color.r,color.g,color.b,opacity); }
}
