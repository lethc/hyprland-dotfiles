pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import "../core"
import "../widgets"

AnimatedPopup {
    id: popup
    required property var barWindow
    required property var state
    property real positionX: 0
    onVisibleChanged: if (!visible) {
        // A finished run is shown until the popup is closed once.
        if (!state.upgrading) resultSeen = true;
    }
    // While an upgrade runs (and once more after it ends) the popup shows its
    // progress instead of the package list.
    property bool resultSeen: true
    readonly property bool progressView: state.upgrading || (state.upgradeFinished && !resultSeen)
    readonly property bool failed: !state.upgrading && !!state.upgradeResult && !state.upgradeResult.ok
    Connections {
        target: popup.state
        function onUpgradingChanged() { if (popup.state.upgrading) popup.resultSeen = false; }
    }
    // 0–1 when pacman reports how many packages it is installing, else -1.
    readonly property real fraction: {
        const status = state.upgradeStatus;
        if (!state.upgrading) return state.upgradeResult?.ok ? 1 : -1;
        if ((status.stage === "install" || status.stage === "hooks") && status.total > 0)
            return Math.min(1, Math.max(0, (status.current - (status.stage === "install" ? 0.5 : 0)) / status.total));
        return -1;
    }
    property real now: Date.now()
    Timer {
        interval: 1000; repeat: true; triggeredOnStart: true
        running: popup.visible
        onTriggered: popup.now = Date.now()
    }
    function duration() {
        const start = state.upgradeStartedAt;
        if (!start) return "";
        const seconds = Math.max(0, Math.round(((state.upgradeEndedAt || new Date(now)) - start) / 1000));
        return Math.floor(seconds / 60) + ":" + String(seconds % 60).padStart(2, "0");
    }
    function stepState(source) {
        const order = ["pacman", "aur"];
        const reached = order.indexOf(state.upgradeReached);
        const mine = order.indexOf(source === "repo" ? "pacman" : "aur");
        if (reached < mine) return state.upgrading || !state.upgradeResult?.ok ? "pending" : "done";
        if (reached > mine) return "done";
        return state.upgrading ? "running" : state.upgradeResult?.ok ? "done" : "failed";
    }
    readonly property string title: progressView || !state.known || state.error ? Language.t("Actualizaciones de Arch Linux")
        : !state.count ? Language.tr("Todo está al día", "Everything is up to date")
        : state.count === 1 ? Language.tr("1 actualización", "1 update")
        : Language.tr("%1 actualizaciones", "%1 updates").arg(state.count)
    function checkedAt() {
        const time = new Date((state.snapshot.checkedAt || 0) * 1000), today = new Date(now);
        if (!state.snapshot.checkedAt) return "";
        return (time.toDateString() === today.toDateString() ? Language.tr("Hoy", "Today") : Qt.formatDateTime(time, "dd/MM")) + " " + Qt.formatDateTime(time, "HH:mm");
    }
    anchor.window: barWindow
    anchor.rect.x: Math.max(8, Math.min(positionX, barWindow.width - implicitWidth - 8))
    anchor.rect.y: DesktopStyle.popupY(barWindow.height, implicitHeight, 6)
    implicitWidth: Math.min(640, barWindow.screen.width - 24)
    readonly property real room: Math.min(580, barWindow.screen.height - barWindow.height - 100)
    // As tall as the longest of the two lists, up to there.
    implicitHeight: progressView ? room : Math.min(room, sources.y + Math.max(repoCard.fullHeight, aurCard.fullHeight) + 60)
    color: "transparent"
    visible: false
    GlassSurface {
        BarReveal { shown: popup.visible }
        anchors.fill: parent
        color: Appearance.panel
        border.color: Appearance.hairline
        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 6 : 20)
        focus: true
        Keys.onEscapePressed: popup.visible = false
        Text {
            objectName: "updates-title"
            x: 20; y: 20
            text: popup.title
            font.family: Appearance.uiFont; font.pixelSize: 18; font.bold: true
            color: Theme.text
        }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 20; y: 16
            spacing: 8
            Text {
                objectName: "updates-checked"
                visible: !popup.progressView
                anchors.verticalCenter: parent.verticalCenter
                text: popup.state.busy ? Language.t("Comprobando…") : popup.checkedAt()
                color: Theme.muted
                font.family: Appearance.uiFont; font.pixelSize: 11
                Accessible.name: Language.t("Última consulta") + ": " + text
            }
            ChoiceChip {
                id: refresh
                objectName: "updates-refresh"
                visible: !popup.progressView
                width: 28
                contentItem: Text {
                    text: "refresh"
                    color: Theme.text
                    font.family: "Material Symbols Rounded"; font.pixelSize: 17
                    // The name of the symbol is wider than the button while it loads.
                    leftPadding: -10; rightPadding: -10
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                }
                enabled: !popup.state.busy && !popup.state.upgrading
                opacity: enabled ? 1 : .5
                activeFocusOnTab: true
                Accessible.name: Language.t("Comprobar ahora")
                onClicked: popup.state.refresh(true)
                ControlToolTip { visible: refresh.hovered; text: Language.t("Comprobar ahora") }
            }
            ChoiceChip {
                width: 28; text: "×"
                Accessible.name: Language.tr("Cerrar", "Close")
                onClicked: popup.visible = false
            }
        }
        Text {
            // The lists say by themselves that they are empty or waiting.
            id: message
            objectName: "updates-error"
            x: 20; y: 58; width: parent.width - 40
            text: popup.state.error ? Language.t(popup.state.known || popup.state.count ? "Se conserva la última lista disponible" : "No se pudo completar la comprobación") + "\n" + popup.state.error : ""
            visible: !!text && !popup.progressView
            textFormat: Text.PlainText
            color: Theme.red
            font.family: Appearance.uiFont; font.pixelSize: 12
            wrapMode: Text.Wrap; maximumLineCount: 4; elide: Text.ElideRight
        }
        Row {
            // pacman and the AUR side by side: both are always in sight.
            id: sources
            visible: !popup.progressView
            x: 20; y: message.visible ? message.y + message.implicitHeight + 12 : 58
            width: parent.width - 40; height: Math.max(0, parent.height - y - 60)
            spacing: 10
            UpdatesSourceCard {
                id: repoCard
                objectName: "updates-repo"
                width: (sources.width - sources.spacing) / 2; height: sources.height
                state: popup.state
                source: "repo"
            }
            UpdatesSourceCard {
                id: aurCard
                objectName: "updates-aur"
                width: repoCard.width; height: sources.height
                state: popup.state
                source: "aur"
            }
        }
        Item {
            id: progressPane
            objectName: "upgrade-progress"
            visible: popup.progressView
            x: 20; y: 60; width: parent.width - 40; height: parent.height - y - 80
            Row {
                id: steps
                width: parent.width; spacing: 8
                Repeater {
                    model: ["repo", "aur"]
                    Rectangle {
                        id: step
                        required property string modelData
                        readonly property string phase: popup.stepState(modelData)
                        width: (steps.width - steps.spacing) / 2; height: 28
                        radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 4 : 14)
                        color: phase === "running" ? Appearance.selection : Appearance.control
                        Text {
                            id: stepMark
                            x: 12; anchors.verticalCenter: parent.verticalCenter
                            text: step.phase === "done" ? "✓" : step.phase === "failed" ? "✕" : step.phase === "running" ? "●" : "○"
                            color: step.phase === "done" ? Theme.green : step.phase === "failed" ? Theme.red
                                : step.phase === "running" ? Theme.accent : Theme.muted
                            font.family: Appearance.uiFont; font.pixelSize: 12; font.bold: true
                            SequentialAnimation on opacity {
                                running: step.phase === "running"; loops: Animation.Infinite
                                NumberAnimation { to: .3; duration: 650; easing.type: Easing.InOutSine }
                                NumberAnimation { to: 1; duration: 650; easing.type: Easing.InOutSine }
                                onRunningChanged: if (!running) stepMark.opacity = 1
                            }
                        }
                        Text {
                            x: 30; width: parent.width - 40; anchors.verticalCenter: parent.verticalCenter
                            text: popup.state.sourceTitle(step.modelData)
                            color: step.phase === "pending" ? Theme.muted : Theme.text
                            font.family: Appearance.uiFont; font.pixelSize: 12; font.bold: step.phase === "running"
                            elide: Text.ElideRight
                        }
                    }
                }
            }
            Text {
                id: stageTitle
                y: 44; width: parent.width - 60
                text: popup.state.upgrading ? popup.state.upgradeStageLabel : popup.state.upgradeResult?.summary || ""
                textFormat: Text.PlainText
                color: popup.failed ? Theme.red : Theme.text
                font.family: Appearance.uiFont; font.pixelSize: 15; font.bold: true
                elide: Text.ElideRight
            }
            Text {
                anchors.right: parent.right; anchors.baseline: stageTitle.baseline
                text: popup.duration()
                color: Theme.muted
                font.family: Appearance.uiFont; font.pixelSize: 12
                font.features: { "tnum": 1 }
            }
            Text {
                id: stageDetail
                y: stageTitle.y + stageTitle.implicitHeight + 4; width: parent.width
                text: {
                    const status = popup.state.upgradeStatus;
                    if (!popup.state.upgrading) return popup.state.upgradeResult?.detail || "";
                    const count = status.total > 0 && status.current > 0
                        ? Language.tr("%1 de %2", "%1 of %2").arg(status.current).arg(status.total) : "";
                    return [status.package || "", count].filter(Boolean).join(" · ");
                }
                visible: !!text
                textFormat: Text.PlainText
                color: Theme.muted
                font.family: Appearance.uiFont; font.pixelSize: 12
                wrapMode: Text.Wrap; maximumLineCount: popup.state.upgrading ? 1 : 4; elide: Text.ElideRight
            }
            Rectangle {
                id: track
                y: (stageDetail.visible ? stageDetail.y + stageDetail.implicitHeight : stageTitle.y + stageTitle.implicitHeight) + 10
                width: parent.width; height: 6
                radius: DesktopStyle.i3 ? 0 : 3
                color: Appearance.control
                clip: true
                Rectangle {
                    // Determinate while pacman counts packages, a sliding band otherwise.
                    id: bar
                    readonly property bool sliding: popup.fraction < 0 && popup.state.upgrading
                    height: parent.height; radius: parent.radius
                    width: sliding ? parent.width * .3 : parent.width * Math.max(0, popup.fraction)
                    color: popup.failed ? Theme.red : !popup.state.upgrading ? Theme.green : Theme.accent
                    Behavior on width { enabled: !bar.sliding; NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }
                    NumberAnimation on x {
                        running: bar.sliding; loops: Animation.Infinite
                        from: -track.width * .3; to: track.width; duration: 1300; easing.type: Easing.InOutQuad
                        onRunningChanged: if (!running) bar.x = 0
                    }
                }
            }
            Rectangle {
                id: logBox
                y: track.y + track.height + 14; width: parent.width; height: parent.height - y
                radius: DesktopStyle.i3 ? 0 : (DesktopStyle.kali ? 4 : 12)
                color: Appearance.control
                ListView {
                    id: output
                    objectName: "upgrade-output"
                    anchors.fill: parent; anchors.margins: 10
                    clip: true
                    model: popup.state.upgradeLog
                    // Follow new output unless the reader scrolled up.
                    property bool following: true
                    onMovementEnded: following = atYEnd
                    onCountChanged: if (following) Qt.callLater(positionViewAtEnd)
                    onVisibleChanged: if (visible) { following = true; Qt.callLater(positionViewAtEnd); }
                    ScrollBar.vertical: ScrollBar {
                        width: 4; policy: ScrollBar.AsNeeded
                        contentItem: Rectangle { implicitWidth: 4; radius: DesktopStyle.i3 ? 0 : 2; color: Theme.muted; opacity: parent.active ? .45 : 0 }
                        background: Item {}
                    }
                    delegate: Text {
                        required property string modelData
                        width: output.width - 8
                        text: modelData
                        textFormat: Text.PlainText
                        wrapMode: Text.WrapAnywhere
                        color: /^(error|==> ERROR)/i.test(modelData) ? Theme.red
                            : /^(warning|==> WARNING)/i.test(modelData) ? Theme.orange
                            : /^(::|==>)/.test(modelData) ? Theme.text : Theme.muted
                        font.family: DesktopStyle.monoFont; font.pixelSize: 11
                    }
                }
                Text {
                    anchors.centerIn: parent
                    visible: !output.count
                    text: popup.state.passwordRequested ? Language.tr("La salida aparecerá al ingresar la contraseña", "Output appears once the password is entered")
                        : Language.tr("Esperando la salida de pacman…", "Waiting for pacman's output…")
                    color: Theme.muted
                    font.family: Appearance.uiFont; font.pixelSize: 12
                }
            }
        }
        Text {
            x: 20; anchors.bottom: parent.bottom; anchors.bottomMargin: 22
            width: parent.width - 40
            visible: popup.state.upgrading
            text: Language.tr("Puedes cerrar esta ventana: la actualización sigue en segundo plano.",
                "You can close this window: the update keeps running in the background.")
            color: Theme.muted
            font.family: Appearance.uiFont; font.pixelSize: 11
            wrapMode: Text.Wrap
        }
        Row {
            anchors.right: parent.right; anchors.rightMargin: 20
            anchors.bottom: parent.bottom; anchors.bottomMargin: 16
            spacing: 8
            ChoiceChip {
                // After a run: back to the (refreshed) package list.
                visible: popup.progressView && !popup.state.upgrading
                text: Language.tr("Ver paquetes", "Show packages")
                activeFocusOnTab: true
                onClicked: popup.resultSeen = true
            }
            DesktopButton {
                // pacman -Syu, then the AUR helper; sudo asks through the password prompt.
                visible: !popup.progressView
                objectName: "updates-install"
                text: Language.tr("Actualizar todo", "Update all")
                implicitHeight: 28; leftPadding: 16; rightPadding: 16
                primary: popup.state.count > 0
                enabled: !popup.state.busy && !popup.state.upgrading
                activeFocusOnTab: true
                Accessible.name: Language.tr("Instalar las actualizaciones de Arch y AUR", "Install the Arch and AUR updates")
                onClicked: popup.state.upgrade("")
            }
        }
    }
}
