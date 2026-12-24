pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Wayland
import QtQuick
import "../core"
import "../services/InputShowLogic.js" as Logic
import "../widgets"

// The keys and the clicks at the bottom of what is being recorded, which is how they get into the
// video. It takes neither the pointer nor the keyboard.
PanelWindow {
    id: panel
    // Shared InputShowState.
    required property var state
    // Its screen. The window's own `screen` changes as it is shown, and what is shown depends on this.
    required property var output
    readonly property var area: state.areaOf(output)
    screen: output
    readonly property bool small: !!area && area.width < 640
    readonly property int textSize: small ? 14 : 22

    // The same rules of blur as the level of the volume.
    WlrLayershell.namespace: "quickshell-osd"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    mask: Region {}
    anchors.left: true
    anchors.bottom: true
    implicitWidth: area ? Math.min(900, Math.max(40, area.width - 16)) : 40
    implicitHeight: textSize * 2 + 12
    margins.left: area ? area.x + Math.round((area.width - implicitWidth) / 2) : 0
    // Over the dock on a whole screen, near the edge of an area.
    margins.bottom: area ? output.height - area.y - area.height + (area.height === output.height ? 100 : Math.min(16, Math.max(0, (area.height - implicitHeight) / 2))) : 0
    visible: !!area && (state.keys || state.clicks || body.opacity > 0)

    Row {
        id: body
        objectName: "keys-shown"
        anchors.bottom: parent.bottom
        anchors.horizontalCenter: parent.horizontalCenter
        spacing: panel.small ? 6 : 8
        opacity: panel.state.shown ? 1 : 0
        // The latest one is what matters when they do not all fit.
        scale: Math.min(1, panel.width / Math.max(1, implicitWidth))
        transformOrigin: Item.Bottom
        Behavior on opacity { NumberAnimation { duration: panel.state.shown ? 60 : 200 } }

        Repeater {
            model: ScriptModel {
                values: panel.state.pills
                objectProp: "id"
            }
            GlassSurface {
                id: pill
                required property var modelData
                readonly property var caps: Logic.caps(modelData, Language.english)
                readonly property bool writing: modelData.text !== undefined
                objectName: "pill"
                height: panel.implicitHeight
                width: line.implicitWidth + panel.textSize * 1.2
                radius: DesktopStyle.i3 ? 0 : DesktopStyle.kali ? 6 : height / 3
                Row {
                    id: line
                    anchors.centerIn: parent
                    spacing: panel.textSize / 3
                    Text {
                        visible: !!pill.modelData.click
                        anchors.verticalCenter: parent.verticalCenter
                        text: "mouse"
                        // Like the ring of ClicksShownPanel.
                        color: pill.modelData.click === "left" ? Theme.accent : pill.modelData.click === "right" ? Theme.orange : Theme.text
                        font.family: "Material Symbols Rounded"; font.pixelSize: panel.textSize * 1.2
                    }
                    Repeater {
                        model: pill.caps.length
                        Row {
                            id: cap
                            required property int index
                            // Without a parent for a moment while its pill goes.
                            anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                            spacing: line.spacing
                            Text {
                                visible: cap.index > 0
                                anchors.verticalCenter: parent.verticalCenter
                                text: "+"
                                color: Theme.muted
                                font.family: Appearance.uiFont; font.pixelSize: panel.textSize * .8
                            }
                            Text {
                                anchors.verticalCenter: parent.verticalCenter
                                text: pill.caps[cap.index] ?? ""
                                textFormat: Text.PlainText
                                color: Theme.text
                                font.family: Appearance.uiFont; font.pixelSize: panel.textSize; font.bold: !pill.writing
                            }
                        }
                    }
                    Text {
                        visible: (pill.modelData.count ?? 1) > 1
                        anchors.verticalCenter: parent.verticalCenter
                        text: "×" + pill.modelData.count
                        color: Theme.accent
                        font.family: Appearance.uiFont; font.pixelSize: panel.textSize * .8; font.bold: true
                    }
                }
            }
        }
    }
}
