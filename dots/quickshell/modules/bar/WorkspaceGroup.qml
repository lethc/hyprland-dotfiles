pragma ComponentBehavior: Bound
import Quickshell
import Quickshell.Hyprland
import QtQuick
import "../../core"
import "../../widgets"

Scope {
    id: group

    required property var barWindow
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
    readonly property Component workspacesComponent: Component {
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            color: "transparent"
            height: Appearance.barControlHeight
            radius: DesktopStyle.i3 ? 0 : (height / 2)
            width: workspaceDots.implicitWidth + 12

            Row {
                id: workspaceDots

                anchors.centerIn: parent
                spacing: 4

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
                    })

                    BarTile {
                        id: workspaceButton

                        required property var modelData
                        readonly property bool selected: group.barWindow.taskWorkspaceName !== "" && group.barWindow.taskWorkspaceName === modelData.name

                        // GNOME-style dot/bar indicators inside a fully rounded group.
                        fill: "transparent"
                        hoverFill: "transparent"
                        hoverInk: Theme.text
                        icon: ""
                        implicitHeight: 18
                        implicitWidth: selected ? 32 : 18
                        ink: Theme.text
                        interactive: true
                        label: ""
                        outline: "transparent"
                        padding: 0
                        radius: DesktopStyle.i3 ? 0 : 12
                        scrollable: true

                        onClicked: group.activateWorkspace(modelData.name)
                        onScrolled: direction => group.scrollWorkspace(direction)

                        Rectangle {
                            anchors.centerIn: parent
                            color: workspaceButton.selected ? Theme.text : Theme.alpha(Theme.text, workspaceButton.hovered ? 0.8 : 0.45)
                            height: workspaceButton.selected ? 6 : 4
                            radius: DesktopStyle.i3 ? 0 : (height / 2)
                            width: workspaceButton.selected ? 24 : 4

                            // Selection is status feedback, so paint it on the
                            // next frame rather than fading through the old dot.
                        }
                    }
                }
            }
        }
    }
    readonly property Component nameComponent: Component {
        Text {
            renderType: Text.CurveRendering
            id: workspaceCaption
            anchors.verticalCenter: parent.verticalCenter
            height: Appearance.barControlHeight
            verticalAlignment: Text.AlignVCenter
            color: AppearanceSettings.workspaceNameMode === "accent" ? Theme.accent : Theme.text
            font.family: Appearance.uiFont
            font.pixelSize: 12
            font.bold: AppearanceSettings.workspaceNameBold
            font.italic: AppearanceSettings.workspaceNameItalic
            style: AppearanceSettings.workspaceNameOutline ? Text.Outline : Text.Normal
            // Use the light/dark palette ink that best contrasts with the fill,
            // including dark accents selected on a dark desktop theme.
            styleColor: Theme.contrast(color, Theme.background) >= Theme.contrast(color, Theme.text) ? Theme.background : Theme.text
            leftPadding: 6
            rightPadding: 6
            text: group.namedWorkspaceLabels[group.barWindow.taskWorkspaceName] || group.names[Number(group.barWindow.taskWorkspaceName)] || group.barWindow.taskWorkspaceName.replace(/^special:/, "")
            Accessible.name: Language.tr("Ventanas y espacios", "Windows and workspaces")
            MouseArea {
                id: workspaceNameMouse
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.RightButton
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                onClicked: event => {
                    if (event.button === Qt.LeftButton)
                        group.windowsRequested();
                    else
                        group.workspaceNameMenuRequested(workspaceCaption);
                }
            }
            BarTooltip {
                target: workspaceCaption
                text: Language.tr("Ventanas y espacios · Super + Tab", "Windows and workspaces · Super + Tab")
                hovered: workspaceNameMouse.containsMouse && !workspaceNameMouse.pressed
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
