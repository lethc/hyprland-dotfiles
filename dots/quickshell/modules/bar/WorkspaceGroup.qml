pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../../core"
import "../../core/WorkspaceApps.js" as Apps
import "../../widgets"

Scope {
    id: group

    required property var barWindow
    required property var desktop
    readonly property var namedWorkspaceLabels: ({
            "K:extra": "Extra",
            "L:extraOne": "Extra I",
            "M:extraTwo": "Extra II",
            "special:notes": Language.t("Notas"),
            "special:todos": Language.t("Tareas"),
            "special:notes-pair": Language.tr("Notas y Obsidian", "Notes and Obsidian")
        })
    readonly property string activeSpecial: barWindow.monitor?.lastIpcObject?.specialWorkspace?.name ?? ""
    readonly property var occupiedSpecials: Array.from(new Set(Hyprland.toplevels.values
        .map(window => window.workspace?.name ?? "")
        .filter(name => name.startsWith("special:"))))
    readonly property var extraSpecials: occupiedSpecials
        .filter(name => !["special:notes", "special:todos", "special:notes-pair-inactive", DockConfig.minimizedWorkspace].includes(name))
        .sort()

    // Workspaces 1-10 shown as Roman numerals; higher numbers fall back to digits.
    readonly property var names: ["", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X"]

    signal windowsRequested
    signal launcherRequested
    signal logoMenuRequested(var item)
    signal workspaceNameMenuRequested(var item)

    function labelFor(name) {
        return namedWorkspaceLabels[name] || names[Number(name)] || name.replace(/^special:/, "");
    }
    function appIdsOn(name) {
        return Hyprland.toplevels.values.filter(window => window.workspace?.name === name && window.wayland).map(window => window.wayland.appId);
    }
    function appName(id) {
        return DesktopEntries.heuristicLookup(id || "")?.name || id;
    }
    function activateWorkspace(name) {
        // Lua mode needs numeric selectors for numbered workspaces and name: for named ones.
        const selector = /^[1-9][0-9]*$/.test(name) ? String(Number(name)) : JSON.stringify("name:" + name);
        const special = barWindow.monitor?.lastIpcObject?.specialWorkspace?.name ?? "";
        let command = "";
        if (special.startsWith("special:"))
            command += "hl.dispatch(hl.dsp.workspace.toggle_special(" + JSON.stringify(special.substring(8)) + ")); ";
        command += "hl.dispatch(hl.dsp.focus({ workspace = " + selector + " }))";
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
    // One capsule with a segment per workspace of this screen. The current one has the pill;
    // the others also show what is open in them.
    readonly property Component workspacesComponent: Component {
        Rectangle {
            id: capsule

            anchors.verticalCenter: parent.verticalCenter
            color: Theme.alpha(Theme.text, 0.09)
            height: Appearance.barControlHeight
            radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 3 : height / 2)
            width: segments.implicitWidth + 4

            Row {
                id: segments

                anchors.centerIn: parent
                spacing: 2

                Repeater {
                    model: Hyprland.workspaces.values.filter(w => !w.name.startsWith("special:") && w.monitor && w.monitor.name === group.barWindow.screen.name).sort((a, b) => {
                        // QML's localeCompare does not implement JavaScript's numeric option.
                        const aNumbered = /^[1-9][0-9]*$/.test(a.name);
                        const bNumbered = /^[1-9][0-9]*$/.test(b.name);
                        if (aNumbered && bNumbered)
                            return Number(a.name) - Number(b.name);
                        if (aNumbered !== bNumbered)
                            return aNumbered ? -1 : 1;
                        return a.name.localeCompare(b.name);
                    }).map(w => w.name)

                    BarTile {
                        id: segment

                        required property string modelData
                        readonly property bool selected: group.barWindow.taskWorkspaceName === modelData
                        readonly property var appIds: group.appIdsOn(modelData)
                        readonly property var apps: selected ? {shown: [], more: 0} : Apps.summary(appIds, group.barWindow.width < 1500 ? 2 : 3)

                        Accessible.name: selected ? Language.tr("Ventanas y espacios", "Windows and workspaces") : tooltipText
                        hoverFill: Appearance.hover
                        implicitHeight: capsule.height - 4
                        implicitWidth: Math.max(22, content.implicitWidth + 14)
                        interactive: true
                        scrollable: true
                        secondaryClick: true
                        tooltipText: selected ? Language.tr("Ventanas y espacios · Super + Tab", "Windows and workspaces · Super + Tab")
                            : [Language.tr("Espacio ", "Workspace ") + group.labelFor(modelData)].concat(Array.from(new Set(appIds.map(id => group.appName(id))))).join(" · ")

                        onClicked: selected ? group.windowsRequested() : group.activateWorkspace(modelData)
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

                            anchors.centerIn: parent
                            spacing: 4

                            Text {
                                anchors.verticalCenter: content.verticalCenter
                                renderType: Text.CurveRendering
                                color: !segment.selected ? Theme.alpha(Theme.text, segment.hovered ? 1 : 0.7) : AppearanceSettings.workspaceNameMode === "accent" ? Theme.accent : Theme.text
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
                                    width: 13
                                    height: 13
                                    sourceSize: Qt.size(26, 26)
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
                    }
                }
            }
        }
    }
    readonly property Component notesComponent: Component {
        SpecialWorkspaceTile {
            workspaceName: "special:notes"
            activeWorkspace: group.activeSpecial
            workspaceLabel: group.namedWorkspaceLabels[workspaceName]
            onScrolled: direction => group.scrollWorkspace(direction)
            icon: "sticky_note_2"
        }
    }
    readonly property Component todosComponent: Component {
        SpecialWorkspaceTile {
            workspaceName: "special:todos"
            activeWorkspace: group.activeSpecial
            workspaceLabel: group.namedWorkspaceLabels[workspaceName]
            onScrolled: direction => group.scrollWorkspace(direction)
            icon: "checklist"
        }
    }
    readonly property Component extraSpecialsComponent: Component {
        Row {
            spacing: Appearance.barControlSpacing
            Repeater {
                model: group.extraSpecials
                SpecialWorkspaceTile {
                    required property string modelData
                    workspaceName: modelData
                    activeWorkspace: group.activeSpecial
                    workspaceLabel: group.namedWorkspaceLabels[workspaceName] || specialName
                    onScrolled: direction => group.scrollWorkspace(direction)
                    icon: workspaceName === "special:notes-pair" ? "view_column" : "layers"
                }
            }
        }
    }
}
