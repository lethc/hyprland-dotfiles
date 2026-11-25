pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"
import "../services/UniversalSearchLogic.js" as SearchLogic

// The translator's quick language picker (Ctrl+O / Ctrl+D): type part of a
// language's name, the list narrows, Enter picks it. Tab moves between the
// source and the target language; Esc goes back to the text.
Rectangle {
    id: picker
    required property var launcher
    required property var universal
    // "from" or "to"; empty while closed.
    property string side: ""
    property int selected: 0
    readonly property bool open: side !== ""
    readonly property var options: side === "to" ? universal.languages.filter(l => l.value !== "auto") : universal.languages
    readonly property var matches: SearchLogic.filterLanguages(options, universal.languageNames, field.text)
    readonly property string current: side === "to" ? universal.translateTo : universal.translateFrom

    signal picked
    signal closed

    function show(which) {
        side = which;
        field.text = "";
        selected = Math.max(0, matches.findIndex(l => l.value === current));
        list.positionViewAtIndex(selected, ListView.Contain);
        field.forceActiveFocus();
    }
    function close() {
        if (!open)
            return;
        side = "";
        closed();
    }
    function choose(index) {
        const language = matches[index];
        if (!language)
            return;
        if (side === "to")
            universal.setLanguages(universal.translateFrom === language.value ? universal.translateTo : universal.translateFrom, language.value);
        else
            universal.setLanguages(language.value, universal.translateTo === language.value && language.value !== "auto" ? universal.translateFrom : universal.translateTo);
        side = "";
        picked();
    }
    function move(step) {
        if (!matches.length)
            return;
        selected = (selected + step + matches.length) % matches.length;
        list.positionViewAtIndex(selected, ListView.Contain);
    }

    visible: open
    width: 280
    height: 46 + Math.min(matches.length, 8) * 30 + (matches.length ? 6 : 26)
    radius: launcher.i3 ? 0 : DesktopStyle.kali ? 4 : 10
    color: launcher.i3 ? launcher.i3Menu.background : Theme.surface
    border.width: 1
    border.color: launcher.i3 ? DesktopStyle.i3Colors.focused.border : Appearance.divider
    z: 20

    // Clicks inside must not reach the launcher's background (which closes it).
    MouseArea {
        anchors.fill: parent
    }
    TextField {
        id: field
        objectName: "translate-language-filter"
        x: 6
        y: 6
        width: parent.width - 12
        height: 32
        placeholderText: picker.side === "to" ? Language.tr("Traducir a…", "Translate to…") : Language.tr("Traducir desde…", "Translate from…")
        color: picker.launcher.ink
        placeholderTextColor: picker.launcher.inkMuted
        font.family: picker.launcher.uiFont
        font.pixelSize: 14
        leftPadding: 10
        background: Rectangle {
            radius: picker.launcher.i3 ? 0 : 6
            color: picker.launcher.controlFill
        }
        onTextChanged: {
            picker.selected = 0;
            list.positionViewAtBeginning();
        }
        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape)
                picker.close();
            else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                picker.choose(picker.selected);
            else if (event.key === Qt.Key_Down)
                picker.move(1);
            else if (event.key === Qt.Key_Up)
                picker.move(-1);
            else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab)
                picker.show(picker.side === "to" ? "from" : "to");
            else if (event.modifiers & Qt.ControlModifier && event.key === Qt.Key_O)
                picker.show("from");
            else if (event.modifiers & Qt.ControlModifier && event.key === Qt.Key_D)
                picker.show("to");
            else
                return;
            event.accepted = true;
        }
    }
    ListView {
        id: list
        objectName: "translate-language-list"
        x: 6
        y: 42
        width: parent.width - 12
        height: Math.min(picker.matches.length, 8) * 30
        clip: true
        model: picker.matches
        ScrollBar.vertical: ScrollBar {
            policy: ScrollBar.AsNeeded
        }
        delegate: Rectangle {
            id: row
            required property var modelData
            required property int index
            width: list.width
            height: 30
            radius: picker.launcher.i3 ? 0 : 6
            color: picker.selected === index ? picker.launcher.selFill : rowMouse.containsMouse ? picker.launcher.hoverFill : "transparent"
            Text {
                x: 10
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 60
                elide: Text.ElideRight
                text: row.modelData.label
                color: picker.selected === row.index ? picker.launcher.inkAccent : picker.launcher.ink
                font.family: picker.launcher.uiFont
                font.pixelSize: 13
            }
            Text {
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                text: row.modelData.value === picker.current ? "✓" : row.modelData.value === "auto" ? "" : row.modelData.value
                color: picker.launcher.inkMuted
                font.family: picker.launcher.uiFont
                font.pixelSize: 11
            }
            MouseArea {
                id: rowMouse
                anchors.fill: parent
                hoverEnabled: true
                onClicked: picker.choose(row.index)
            }
        }
    }
    Text {
        visible: !picker.matches.length
        x: 16
        y: 48
        text: Language.tr("Ningún idioma coincide", "No language matches")
        color: picker.launcher.inkMuted
        font.family: picker.launcher.uiFont
        font.pixelSize: 12
    }
}
