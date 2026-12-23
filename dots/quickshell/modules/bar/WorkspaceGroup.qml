pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../../core"
import "../../core/WorkspaceApps.js" as Apps
import "../../core/WorkspaceMap.js" as Plan
import "../../widgets"

Scope {
    id: group

    required property var barWindow
    required property var desktop
    required property var layoutState
    readonly property var namedWorkspaceLabels: ({
            "K:extra": "Extra",
            "L:extraOne": "Extra I",
            "M:extraTwo": "Extra II",
            "special:notes": Language.t("Notas"),
            "special:todos": Language.t("Tareas"),
            "special:notes-pair": Language.tr("Notas y Obsidian", "Notes and Obsidian")
        })
    readonly property var specialIcons: ({
            "special:notes": "sticky_note_2",
            "special:todos": "checklist",
            "special:notes-pair": "view_column"
        })
    // Special workspaces with windows, plus the one open here even if it is empty: tasks,
    // notes and then the rest by name.
    readonly property var specials: {
        const occupied = Hyprland.toplevels.values.map(window => window.workspace?.name ?? "")
            .filter(name => name.startsWith("special:") && !["special:notes-pair-inactive", DockConfig.minimizedWorkspace].includes(name));
        const current = isSpecial(barWindow.taskWorkspaceName) ? [barWindow.taskWorkspaceName] : [];
        const first = ["special:todos", "special:notes"];
        const found = Array.from(new Set(occupied.concat(current)));
        return first.filter(name => found.includes(name)).concat(found.filter(name => !first.includes(name)).sort());
    }
    readonly property var numbered: Hyprland.workspaces.values.filter(w => !isSpecial(w.name) && w.monitor && w.monitor.name === barWindow.screen.name).sort((a, b) => {
        // QML's localeCompare does not implement JavaScript's numeric option.
        const aNumbered = /^[1-9][0-9]*$/.test(a.name);
        const bNumbered = /^[1-9][0-9]*$/.test(b.name);
        if (aNumbered && bNumbered)
            return Number(a.name) - Number(b.name);
        if (aNumbered !== bNumbered)
            return aNumbered ? -1 : 1;
        return a.name.localeCompare(b.name);
    }).map(w => w.name)
    // Text, so that it only changes when the workspaces do and not with every window: the
    // segments would be created again under the pointer.
    readonly property string segmentNames: numbered.concat(specials).join("\n")

    // Workspaces 1-10 shown as Roman numerals; higher numbers fall back to digits.
    readonly property var names: ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]

    signal windowsRequested
    signal launcherRequested
    signal logoMenuRequested(var item)
    signal workspaceNameMenuRequested(var item)
    signal layoutMenuRequested(var item)
    signal layoutHoverChanged(bool inside)
    // Skyline: with a click.
    signal layoutMenuToggled(var item)
    // The workspace whose layouts open when it arrives on screen. By name: leaving an empty
    // workspace removes it, and all the plans are made again.
    property string layoutWanted: ""
    onLayoutWantedChanged: if (layoutWanted)
        wantedLimit.restart()
    Timer {
        id: wantedLimit
        interval: 1500
        onTriggered: group.layoutWanted = ""
    }

    function isSpecial(name) {
        return name.startsWith("special:");
    }
    function toggleSpecial(name) {
        // Lua decimal escapes preserve arbitrary names as string data.
        const escaped = name.slice(8).replace(/["\\\x00-\x1f]/g, char => "\\" + ("00" + char.charCodeAt(0)).slice(-3));
        Language.execDetached(["hyprctl", "eval", 'hl.dispatch(hl.dsp.workspace.toggle_special("' + escaped + '"))']);
    }
    function labelFor(name) {
        return namedWorkspaceLabels[name] || names[Number(name)] || name.replace(/^special:/, "");
    }
    function appIdsOn(name) {
        return Hyprland.toplevels.values.filter(window => window.workspace?.name === name && window.wayland).map(window => window.wayland.appId);
    }
    function appName(id) {
        return DesktopEntries.heuristicLookup(id || "")?.name || id;
    }
    // What the plan of a workspace needs of each of its windows (core/WorkspaceMap.js).
    readonly property var area: Plan.area(barWindow.monitor?.lastIpcObject)
    function windowsOn(name) {
        return Hyprland.toplevels.values.filter(window => window.workspace?.name === name).map(window => {
            const ipc = window.lastIpcObject ?? {};
            const app = window.wayland?.appId ?? ipc.class ?? "";
            return {
                app: app, address: ipc.address, at: ipc.at, size: ipc.size, floating: ipc.floating, fullscreen: ipc.fullscreen > 0,
                hidden: ipc.hidden === true, order: ipc.focusHistoryID, active: window.wayland?.activated ?? false
            };
        });
    }
    function describe(name) {
        const layout = layoutState.layoutOf(name).name;
        if (isSpecial(name))
            return [labelFor(name), layout].join(" · ");
        return [Language.tr("Espacio ", "Workspace ") + labelFor(name), layout].concat(Array.from(new Set(appIdsOn(name).map(id => appName(id))))).join(" · ");
    }
    function windowCommand(address) {
        return /^0x[0-9a-fA-F]+$/.test(address ?? "") ? 'hl.dispatch(hl.dsp.focus({ window = "address:' + address + '" }))' : "";
    }
    function focusWindow(address) {
        const command = windowCommand(address);
        if (command)
            Language.execDetached(["hyprctl", "eval", command]);
    }
    // `address`: the window to focus there, if any.
    function activateWorkspace(name, address) {
        // Lua mode needs numeric selectors for numbered workspaces and name: for named ones.
        const selector = /^[1-9][0-9]*$/.test(name) ? String(Number(name)) : JSON.stringify("name:" + name);
        const special = barWindow.monitor?.lastIpcObject?.specialWorkspace?.name ?? "";
        let command = "";
        if (special.startsWith("special:"))
            command += "hl.dispatch(hl.dsp.workspace.toggle_special(" + JSON.stringify(special.substring(8)) + ")); ";
        command += "hl.dispatch(hl.dsp.focus({ workspace = " + selector + " }))";
        if (windowCommand(address))
            command += "; " + windowCommand(address);
        Language.execDetached(["hyprctl", "eval", command]);
    }
    function scrollWorkspace(direction) {
        const configHome = Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config";
        Language.execDetached([configHome + "/hypr/dots/.scripts/Hyprland/switchActiveWorkspace", direction > 0 ? "up" : "down", "pointer"]);
    }

    readonly property Component logoComponent: Component {
        BarTile {
            id: launcherButton

            Accessible.name: Language.t("Abrir launcher; clic derecho para elegir el color de Arch")

            // Keep it visually lightweight like the power button.
            fill: "transparent"
            tiled: DesktopStyle.skyline
            bare: true
            hoverFill: Appearance.hover
            hoverInk: Theme.accent
            icon: ""
            implicitHeight: Appearance.barControlHeight
            ink: Theme.accent
            interactive: true
            outline: "transparent"
            padding: 6
            secondaryClick: true

            onClicked: group.launcherRequested()
            onRightClicked: group.logoMenuRequested(launcherButton)

            ArchLogo {
                anchors.centerIn: parent
                height: 16
                width: 16
            }
        }
    }
    readonly property Component workspacesComponent: DesktopStyle.skyline ? plansComponent : segmentsComponent
    // Skyline: a tile per workspace with the plan of its windows, and the current layout.
    readonly property Component plansComponent: Component {
        Row {
            anchors.verticalCenter: parent.verticalCenter
            height: Appearance.barControlHeight
            spacing: Appearance.barIslands ? 4 : 6

            Repeater {
                model: group.segmentNames ? group.segmentNames.split("\n") : []

                WorkspaceMap {
                    required property string modelData

                    group: group
                    workspace: modelData
                }
            }
            WorkspaceLayoutPiece {
                group: group
            }
        }
    }
    // The other styles: a segment per workspace of this screen, then the special ones, straight on the bar. The
    // current one has the pill, and in it the button of its layout; the other numbered ones
    // show what is open in them.
    readonly property Component segmentsComponent: Component {
        Item {
            anchors.verticalCenter: parent.verticalCenter
            height: Appearance.barControlHeight
            width: segments.implicitWidth

            Row {
                id: segments

                anchors.centerIn: parent
                spacing: 2

                Repeater {
                    model: group.segmentNames ? group.segmentNames.split("\n") : []

                    BarTile {
                        id: segment

                        required property string modelData
                        readonly property bool selected: group.barWindow.taskWorkspaceName === modelData
                        readonly property bool special: group.isSpecial(modelData)
                        readonly property var appIds: special ? [] : group.appIdsOn(modelData)
                        readonly property var apps: selected ? {shown: [], more: 0} : Apps.summary(appIds, group.barWindow.width < 1500 ? 2 : 3)
                        // The part that is the workspace itself; the rest of the pill is its layout.
                        readonly property real ownWidth: Math.max(22, content.implicitWidth + (special ? 10 : selected ? 13 : 14))

                        Accessible.name: selected && !special ? Language.tr("Ventanas y espacios", "Windows and workspaces") : tooltipText
                        hoverFill: Appearance.hover
                        implicitHeight: Appearance.barControlHeight
                        implicitWidth: ownWidth + (selected ? layoutButton.implicitWidth : 0)
                        interactive: true
                        scrollable: true
                        secondaryClick: !special
                        tooltipText: special ? group.labelFor(modelData)
                            : selected ? Language.tr("Ventanas y espacios · Super + Tab", "Windows and workspaces · Super + Tab")
                            : [Language.tr("Espacio ", "Workspace ") + group.labelFor(modelData)].concat(Array.from(new Set(appIds.map(id => group.appName(id))))).join(" · ")

                        onClicked: special ? group.toggleSpecial(modelData) : selected ? group.windowsRequested() : group.activateWorkspace(modelData)
                        onRightClicked: group.workspaceNameMenuRequested(segment)
                        onScrolled: direction => group.scrollWorkspace(direction)

                        // Selection is status feedback, so paint it on the next frame rather
                        // than fading through the tile's own colour.
                        Rectangle {
                            anchors.fill: parent
                            color: Appearance.selection
                            radius: segment.radius
                            visible: segment.selected
                        }
                        Row {
                            id: content

                            // As tall as the segment, on whole pixels: centred by its own odd
                            // height, the numeral stood half a pixel above the rest of the bar.
                            height: parent.height
                            spacing: 5
                            x: Math.round((segment.ownWidth - width) / 2)

                            Text {
                                anchors.verticalCenter: content.verticalCenter
                                renderType: Text.CurveRendering
                                visible: segment.special
                                color: Theme.text
                                font.family: "Material Symbols Rounded"
                                font.pixelSize: 16
                                font.variableAxes: ({FILL: 0, wght: 400, GRAD: 0, opsz: 24})
                                text: group.specialIcons[segment.modelData] || "layers"
                            }
                            Text {
                                height: content.height
                                verticalAlignment: Text.AlignVCenter
                                renderType: Text.CurveRendering
                                visible: !segment.special
                                color: segment.selected && AppearanceSettings.workspaceNameMode === "accent" ? Theme.accent : Theme.text
                                font.family: Appearance.uiFont
                                font.pixelSize: 12
                                font.bold: segment.selected && AppearanceSettings.workspaceNameBold
                                font.italic: segment.selected && AppearanceSettings.workspaceNameItalic
                                style: segment.selected && AppearanceSettings.workspaceNameOutline ? Text.Outline : Text.Normal
                                // Use the light/dark palette ink that best contrasts with the fill,
                                // including dark accents selected on a dark desktop theme.
                                styleColor: Theme.contrast(color, Theme.background) >= Theme.contrast(color, Theme.text) ? Theme.background : Theme.text
                                text: group.labelFor(segment.modelData)
                                textFormat: Text.PlainText
                            }
                            Repeater {
                                model: segment.apps.shown

                                AppIcon {
                                    required property string modelData

                                    anchors.verticalCenter: content.verticalCenter
                                    width: 14
                                    height: 14
                                    sourceSize: Qt.size(28, 28)
                                    iconSource: group.desktop.windowIcon(modelData)
                                }
                            }
                            Text {
                                anchors.verticalCenter: content.verticalCenter
                                renderType: Text.CurveRendering
                                visible: segment.apps.more > 0
                                color: Theme.alpha(Theme.text, 0.7)
                                font.family: Appearance.uiFont
                                font.pixelSize: 10
                                text: "+" + segment.apps.more
                            }
                        }
                        WorkspaceLayoutButton {
                            id: layoutButton

                            anchors.right: parent.right
                            implicitHeight: segment.implicitHeight
                            layoutState: group.layoutState
                            visible: segment.selected

                            onHoverChanged: inside => group.layoutHoverChanged(inside)
                            onMenuRequested: item => group.layoutMenuRequested(item)
                            onScrolled: direction => group.scrollWorkspace(direction)
                        }
                    }
                }
            }
        }
    }
}
