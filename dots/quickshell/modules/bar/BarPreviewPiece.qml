pragma ComponentBehavior: Bound
import QtQuick
import "../../core"
import "../../core/TaskbarFit.js" as Fit
import "../../widgets"

// A piece of the Skyline bar in the preview of Settings (SettingsBarPreview), drawn by the same
// controls as the bar from what the bar published of them (`entry.look`, core/BarPreview.js).
Loader {
    id: piece

    property var entry: ({key: ""})
    readonly property var look: entry.look ?? ({})
    // Room for the applications and the menu, which take all there is in the bar.
    readonly property int room: 230

    // Nothing here takes the pointer: it belongs to the preview.
    enabled: false
    height: Appearance.barControlHeight
    sourceComponent: entry.key === "left:arch" ? logo : entry.key === "clock" ? clock
        : ({spaces: spaces, apps: apps, menu: menu, metric: metric, rate: rate})[look.kind] ?? (entry.key.startsWith("tray:") ? tray : cell)

    Component {
        id: logo
        Item {
            implicitWidth: 18
            ArchLogo {
                anchors.centerIn: parent
                width: 16
                height: 16
            }
        }
    }
    Component {
        id: clock
        BarClock {}
    }
    Component {
        id: tray
        Item {
            implicitWidth: 14
            Image {
                anchors.centerIn: parent
                width: 14
                height: 14
                source: piece.entry.iconSource || ""
                smooth: true
                mipmap: true
            }
        }
    }
    Component {
        id: metric
        RingMetric {
            tiled: true
            metricKey: piece.look.metricKey ?? ""
            title: piece.look.title ?? ""
            label: piece.look.label ?? ""
            symbol: piece.look.symbol ?? ""
            value: piece.look.value ?? 0
        }
    }
    Component {
        id: rate
        BarCell {
            implicitWidth: bare ? 39 : 49
            NetworkSpark {
                anchors.centerIn: parent
                download: piece.look.download ?? []
                upload: piece.look.upload ?? []
            }
        }
    }
    Component {
        id: cell
        BarCell {
            id: control
            // Without a look (another screen's bar still to answer, a control of the catalogue):
            // the icon, or the text of the piece.
            readonly property bool known: piece.look.kind === "cell"
            readonly property bool arrow: piece.entry.key === "tray-toggle"
            icon: known ? piece.look.icon : piece.entry.label || piece.entry.iconSource ? "" : piece.entry.icon || "widgets"
            label: known ? piece.look.label : piece.entry.label || ""
            level: known ? piece.look.level : -1
            active: known && piece.look.active
            emphasized: known && piece.look.emphasized
            ink: known ? piece.look.ink : Theme.text
            tone: known ? piece.look.tone : Theme.text
            fill: known ? piece.look.fill : "transparent"
            outline: known ? piece.look.outline : "transparent"
            padding: known ? piece.look.padding : bare ? 3 : 6
            bare: arrow || Appearance.barIslands

            Image {
                anchors.centerIn: parent
                width: 14
                height: 14
                source: piece.entry.iconSource || ""
                smooth: true
                mipmap: true
                fillMode: Image.PreserveAspectFit
            }
            ControlCenterGlyph {
                anchors.centerIn: parent
                visible: piece.entry.key === "settings" && control.icon === ""
            }
        }
    }
    Component {
        id: spaces
        Row {
            id: row
            // What the pieces ask of WorkspaceGroup, answered with the published data.
            readonly property QtObject group: QtObject {
                readonly property var list: piece.look.spaces ?? []
                readonly property var area: piece.look.area ?? null
                readonly property var barWindow: ({taskWorkspaceName: piece.look.current ?? ""})
                readonly property var layoutState: ({selected: piece.look.layout ?? {name: "", shortName: "", icon: ""}})
                readonly property var specialIcons: list.reduce((icons, space) => Object.assign(icons, {[space.name]: space.icon}), {})
                function space(name) {
                    return list.find(space => space.name === name);
                }
                function isSpecial(name) {
                    return name.startsWith("special:");
                }
                function labelFor(name) {
                    return space(name)?.label ?? name;
                }
                function describe(name) {
                    return labelFor(name);
                }
                function windowsOn(name) {
                    return space(name)?.windows ?? [];
                }
            }
            readonly property string names: group.list.map(space => space.name).join("\n")
            spacing: Appearance.barIslands ? 4 : 6

            Repeater {
                model: row.names ? row.names.split("\n") : []
                WorkspaceMap {
                    required property string modelData
                    group: row.group
                    workspace: modelData
                }
            }
            WorkspaceLayoutPiece {
                group: row.group
            }
        }
    }
    Component {
        id: apps
        Row {
            id: taskRow
            readonly property var list: piece.look.apps ?? []
            readonly property var fit: Fit.fit(list.map(app => app.width), piece.look.named ?? -1, piece.room, true)
            // As in the bar: what does not fit is out of sight.
            readonly property int count: fit.width <= piece.room ? list.length : Math.floor(piece.room / (Fit.iconWidth + Fit.gap))
            spacing: Fit.gap

            Repeater {
                model: taskRow.count
                Item {
                    id: app
                    required property int index
                    readonly property var info: taskRow.list[index] ?? null
                    readonly property bool named: taskRow.fit.mode === "names" || (taskRow.fit.mode === "active" && index === piece.look.named)
                    width: taskRow.fit.widths[index] ?? Fit.iconWidth
                    height: Appearance.barControlHeight
                    AppIcon {
                        x: app.named ? 7 : (app.width - width) / 2
                        anchors.verticalCenter: parent.verticalCenter
                        width: 14
                        height: 14
                        sourceSize: Qt.size(28, 28)
                        iconSource: app.info?.icon ?? ""
                    }
                    Text {
                        visible: app.named
                        renderType: Text.CurveRendering
                        anchors.fill: parent
                        anchors.leftMargin: 26
                        anchors.rightMargin: 5
                        color: Theme.text
                        font.family: Appearance.uiFont
                        font.pixelSize: 12
                        font.bold: app.info?.active ?? false
                        text: app.info?.name ?? ""
                        textFormat: Text.PlainText
                        elide: Text.ElideRight
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
        }
    }
    Component {
        id: menu
        Text {
            renderType: Text.CurveRendering
            // The bar gives each entry 10 px at either side.
            leftPadding: 10
            rightPadding: 10
            width: Math.min(piece.room, implicitWidth)
            verticalAlignment: Text.AlignVCenter
            color: Theme.text
            font.family: Appearance.uiFont
            font.pixelSize: 12
            text: (piece.look.labels ?? []).join("      ")
            textFormat: Text.PlainText
            elide: Text.ElideRight
        }
    }
}
