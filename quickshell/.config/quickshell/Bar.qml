import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland

// Borderless Shoji Top Bar (DESIGN.md §6.1): a single continuous, edge-to-edge Shoji veil
// flush at the top edge ending in a feathered mist bottom edge (Ma) instead of a hard 1 px border.
PanelWindow {
    id: root
    required property date now
    anchors { top: true; left: true; right: true }
    margins { top: 0; left: 0; right: 0 }
    implicitHeight: Theme.barHeight
    // Reserves the exact bar height flush at the top of the monitor.
    exclusionMode: ExclusionMode.Auto
    focusable: false

    // A Hyprland grab admits both the popup and its anchor surface. Route any
    // keyboard input delivered to the bar to the sheet's remembered control.
    readonly property var currentSheet: [systemPopup, centerSheet, rightSheet].find(sheet => sheet.shown) || null
    // A sheet grows from the control that opened it: `x` in the bar's coordinates.
    function aim(sheet: var, x: real): void { sheet.originX = x - sheet.anchor.rect.x; }
    function clusterCenter(view: string): real {
        if (view === "media") return barContent.x + centerZone.x + mediaButton.x + mediaButton.width / 2;
        return barContent.x + rightZone.x + controls.x + controls.centerFor(view);
    }
    // Opens the control centre on a panel (IPC and `mixer toggle`): network, bluetooth, output, input, battery.
    function openPanel(name: string): void {
        centerSheet.dismiss(); systemPopup.dismiss();
        if (!rightSheet.shown) aim(rightSheet, clusterCenter("controlcentre"));
        rightSheet.show(name);
    }
    // Opens, switches, or closes the shared centered Washi sheet ("calendar" <-> "media").
    function toggleCenter(page: string): void {
        systemPopup.dismiss(); rightSheet.dismiss();
        if (centerSheet.shown && centerSheet.page === page) { centerSheet.dismiss(); return; }
        if (!centerSheet.shown) {
            const x = page === "media"
                ? barContent.x + centerZone.x + mediaButton.x + mediaButton.width / 2
                : barContent.x + centerZone.x + clockDisplay.x + clockDisplay.width / 2;
            const anchorX = Math.round((root.width - centerSheet.targetWidthFor(page)) / 2);
            centerSheet.originX = x - anchorX;
        }
        centerSheet.toggle(page);
    }
    // A right-zone control: a second click on the sheet it shows closes it; with another showing,
    // its sheet slides in on the same Washi surface; with none, it blooms from it.
    function toggleRight(view: string, page: string): void {
        if (rightSheet.shown && rightSheet.page === page) { rightSheet.dismiss(); return; }
        if (!rightSheet.shown) aim(rightSheet, clusterCenter(view));
        rightSheet.show(page);
    }

    onCurrentSheetChanged: if (currentSheet && contentItem.Window.window && contentItem.Window.window.active) contentItem.forceActiveFocus()
    contentItem {
        focus: true
        Keys.priority: Keys.BeforeItem
        Keys.forwardTo: root.currentSheet ? [root.currentSheet.keyTarget] : []
        Keys.onTabPressed: event => { if (root.currentSheet) { root.currentSheet.advanceFocus(true); event.accepted = true; } else event.accepted = false; }
        Keys.onBacktabPressed: event => { if (root.currentSheet) { root.currentSheet.advanceFocus(false); event.accepted = true; } else event.accepted = false; }
    }
    Connections {
        target: root.contentItem.Window.window
        function onActiveChanged(): void {
            if (root.currentSheet && root.contentItem.Window.window && root.contentItem.Window.window.active) root.contentItem.forceActiveFocus();
        }
    }

    color: "transparent"
    WlrLayershell.namespace: "quickshell"

    // Continuous edge-to-edge Shoji veil body (flush top/sides, zero hard border).
    GlassSurface {
        id: barVeil
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        height: Theme.barHeight - 7
        material: "veil"
        radius: 0
        border.width: 0
        opticalRim: false
        grain: true
    }

    // Feathered Ma (間) mist bottom edge (7 px vertical fade instead of a hard 1 px line).
    Rectangle {
        id: mistEdge
        anchors.top: barVeil.bottom
        anchors.left: parent.left
        anchors.right: parent.right
        height: 7
        gradient: Gradient {
            orientation: Gradient.Vertical
            GradientStop { position: 0.0; color: Theme.palette.veil }
            GradientStop { position: 0.45; color: Theme.fade(Theme.palette.veil, Theme.palette.veil.a * 0.42) }
            GradientStop { position: 1.0; color: Theme.fade(Theme.palette.veil, 0.0) }
        }
    }

    // Three balanced zones across the continuous Shoji veil.
    Item {
        id: barContent
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 16

        // Left zone: clean full-pill WorkspaceIndicator + delicate ink divider + 4-stem System pulse.
        Row {
            id: leftZone
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            height: Theme.barHeight
            spacing: 12

            WorkspaceIndicator {
                id: workspaces
                anchors.verticalCenter: parent.verticalCenter
                screen: root.screen
            }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 1
                height: 14
                radius: .5
                color: Theme.fade(Theme.palette.text, .12)
            }

            Telemetry {
                id: telemetry
                anchors.verticalCenter: parent.verticalCenter
                activeTab: systemPopup.shown ? systemPopup.tab : ""
                onRequested: key => {
                    centerSheet.dismiss();
                    rightSheet.dismiss();
                    root.aim(systemPopup, barContent.x + leftZone.x + telemetry.x + telemetry.centerFor(key));
                    systemPopup.open(key);
                }
            }
        }

        // Middle zone: Living Centrepiece — ClockDisplay (+ MediaButton weaving silk wave & lyrics while playing).
        Row {
            id: centerZone
            anchors.centerIn: parent
            height: Theme.barHeight
            spacing: 0

            ClockDisplay {
                id: clockDisplay
                anchors.verticalCenter: parent.verticalCenter
                now: root.now
                expanded: centerSheet.shown && centerSheet.page === "calendar"
                onClicked: root.toggleCenter("calendar")
            }

            Item {
                id: centerDivider
                anchors.verticalCenter: parent.verticalCenter
                width: mediaButton.visible ? 13 : 0
                height: 14
                opacity: mediaButton.opacity
                clip: true
                Behavior on width { NumberAnimation { duration: Theme.motionIsland; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveEaseOut } }
                Rectangle {
                    anchors.centerIn: parent
                    width: 1
                    height: 14
                    radius: .5
                    color: Theme.fade(Theme.palette.text, .12)
                }
            }

            MediaButton {
                id: mediaButton
                anchors.verticalCenter: parent.verticalCenter
                selected: centerSheet.shown && centerSheet.page === "media"
                maxTextWidth: Math.max(120, Math.min(360, barContent.width - Math.max(leftZone.width, rightZone.width) * 2 - clockDisplay.width - 72))
                onClicked: root.toggleCenter("media")
            }
        }

        // Right zone: Recording, IME, ControlCluster, Notifications, Power.
        Item {
            id: rightZone
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: controls.implicitWidth
            height: Theme.barHeight

            ControlCluster {
                id: controls
                anchors.centerIn: parent
                activeView: Power.visible && Power.screen === root.screen ? "power"
                    : rightSheet.shown ? rightSheet.sheet : ""
                onRequested: view => {
                    centerSheet.dismiss(); systemPopup.dismiss();
                    if (view === "power") { rightSheet.dismiss(); Power.toggle(root.screen); }
                    // The cluster always leads to the main page: from a panel it goes back first.
                    else if (view === "controlcentre") root.toggleRight(view, "");
                    else if (view === "notifications") root.toggleRight(view, view);
                }
            }
        }
    }

    SystemPopup {
        id: systemPopup
        panel: root
        anchor.rect.x: 14
    }
    CenterSheet {
        id: centerSheet
        now: root.now
        panel: root
        anchor.rect.x: Math.round((root.width - width) / 2)
    }
    RightSheet {
        id: rightSheet
        panel: root
        anchor.rect.x: root.width - width - 14
    }

    // `qs ipc call mixer toggle`: the focused screen's bar opens or closes the sound controls.
    Connections {
        target: Mixer
        function onToggleRequested(): void {
            const focused = Hyprland.focusedMonitor;
            if (focused && focused.name !== root.screen.name) return;
            if (rightSheet.shown && rightSheet.page === "output") rightSheet.dismiss();
            else root.openPanel("output");
        }
    }
    // `qs ipc call notifications toggle`: the focused screen's bar opens or closes the notifications.
    Connections {
        target: Notifications
        function onToggleRequested(): void {
            const focused = Hyprland.focusedMonitor;
            if (!focused || focused.name === root.screen.name) controls.requested("notifications");
        }
    }

    // Local inspection and popup dismissal for native regression checks; no daemon,
    // global shortcuts, compositor rules or test polling (the notification server is Notifications).
    IpcHandler {
        target: "q0-" + root.screen.name
        function closeCalendar(): void { centerSheet.dismiss(); systemPopup.dismiss(); }
        // Opens a sheet as its bar control would: calendar, a metric (CPU, GPU, MEM, DSK), controlcentre, media, notifications;
        // or a control centre panel: network, bluetooth, output, input, battery (connectivity, sound, audio and devices map onto them).
        function open(name: string): void {
            const panel = ({network: "network", connectivity: "network", bluetooth: "bluetooth", sound: "output", audio: "output", devices: "output", output: "output", input: "input", microphone: "input", battery: "battery"})[name];
            if (panel) root.openPanel(panel);
            else if (name === "calendar") root.toggleCenter("calendar");
            else if (["CPU", "GPU", "MEM", "DSK"].includes(name)) telemetry.requested(name);
            else if (name === "media") root.toggleCenter("media");
            else controls.requested(name);
        }
        function closeControls(): void { rightSheet.dismiss(); }
        function inspect(): string {
            return JSON.stringify({screen: root.screen.name, renderer: ({[GraphicsInfo.Software]: "software", [GraphicsInfo.OpenGL]: "opengl", [GraphicsInfo.Vulkan]: "vulkan"})[barVeil.GraphicsInfo.api] || String(barVeil.GraphicsInfo.api), lua: Hyprland.usingLua,
                width: root.width, height: root.height, centers: ["notifications","media","audio","connectivity","battery","controlcentre","power"].reduce((result, v) => { result[v] = root.clusterCenter(v); return result; }, {}), clockCenter: barContent.x + centerZone.x + clockDisplay.x + clockDisplay.width / 2,
                leftWidth: leftZone.width, rightWidth: rightZone.width,
                workspace: workspaces.active ? workspaces.active.id : null, focused: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : null,
                slots: workspaces.workspaces.map(w => ({id: w.id, windows: w.toplevels.values.length, urgent: w.urgent})),
                indicator: workspaces.indicatorState(),
                calendar: {visible: centerSheet.shown && centerSheet.page === "calendar", month: centerSheet.monthIso, selected: centerSheet.selectedIso, pickingYear: centerSheet.pickingYear, keyboardFocus: centerSheet.hasKeyboardFocus, grabActive: centerSheet.grabActive},
                theme: Theme.inspection(),
                readings: {cpu: Metrics.cpu, gpu: Metrics.gpu, memory: Metrics.memory, disk: Metrics.disk,
                    cpuHint: Metrics.cpuHint, gpuHint: Metrics.gpuHint, memoryHint: Metrics.memoryHint, diskHint: Metrics.diskHint, cpuSeverity: Metrics.cpuSeverity,
                    volume: Mixer.reading(Mixer.output), brightness: Brightness.value, battery: Battery.value},
                controlCentre: {visible: rightSheet.shown && rightSheet.sheet === "controlcentre", grabActive: rightSheet.grabActive, keyboardFocus: rightSheet.hasKeyboardFocus,
                    height: rightSheet.height, originX: rightSheet.originX, lit: controls.lit, panel: rightSheet.page,
                    wifi: {on: Connectivity.wifiEnabled, busy: Connectivity.wifiBusy, detail: Connectivity.wifiDetail},
                    bluetooth: {on: Connectivity.bluetoothOn, busy: Connectivity.bluetoothBusy, detail: Connectivity.bluetoothDetail},
                    battery: {available: Battery.available, value: Battery.value, estimate: Battery.estimate},
                    profile: Performance.selected},
                controls: {
                    output: Mixer.entry(Mixer.output),
                    input: Object.assign({}, Mixer.entry(Mixer.microphone), {muted: Mixer.micMuted}),
                    brightness: {available: Brightness.available, raw: Brightness.actual, maximum: Brightness.maximum, busy: Brightness.busy, error: Brightness.error},
                    battery: {available: Battery.available, percent: Battery.percent, status: Battery.status, severity: Battery.severity, icon: Battery.icon,
                        limit: Battery.limit, limitPath: Battery.limitPath, limitOn: Battery.limitOn, limitWanted: Battery.limitWanted,
                        health: Battery.health, warning: Battery.warning}},
                media: {barVisible: Media.playing, tone: String(Media.tone), barWidth: mediaButton.visible ? mediaButton.width : 0, offset: mediaButton.offset, visible: centerSheet.shown && centerSheet.page === "media", grabActive: centerSheet.grabActive, keyboardFocus: centerSheet.hasKeyboardFocus, width: centerSheet.width, height: centerSheet.height,
                    lyrics: centerSheet.lyricsShown, lyricsResult: (Lyrics.resultFor(centerSheet.player) || {kind: ""}).kind, title: Media.title, artist: Media.artist,
                    status: Media.status, selected: Media.player ? Media.player.dbusName : "",
                    players: Media.players.map(p => ({name: p.dbusName, identity: p.identity, playing: p.isPlaying,
                        previous: p.canGoPrevious, next: p.canGoNext, toggle: p.canTogglePlaying}))},
                power: { visible: Power.visible, screen: Power.screen ? Power.screen.name : null, busy: Power.busy },
                batteryPanel: {visible: rightSheet.shown && rightSheet.page === "battery", health: Battery.health, supported: ["power-saver","balanced","performance"].filter(k => Performance.supported(k))},
                connectivity: {visible: rightSheet.shown && ["network", "bluetooth"].includes(rightSheet.page), section: rightSheet.page, available: Connectivity.available, connected: Connectivity.connected, wifiEnabled: Connectivity.wifiEnabled, strength: Connectivity.strength, networks: Connectivity.networks.length, bluetoothAvailable: !!Connectivity.adapter, bluetoothConnected: Connectivity.bluetoothConnected, bluetoothListed: Connectivity.bluetoothListed.map(d => d.name + (d.paired ? " (paired)" : "")), bluetoothAll: Connectivity.bluetoothDevices.length, scanning: Connectivity.scanning, discovering: Connectivity.discovering},
                notifications: {count: Notifications.count, dnd: Notifications.dnd, visible: rightSheet.shown && rightSheet.page === "notifications", grabActive: rightSheet.grabActive, keyboardFocus: rightSheet.hasKeyboardFocus, height: rightSheet.height, popups: Notifications.popupsShown},
                time: Qt.formatDateTime(root.now, "yyyy-MM-dd HH:mm:ss")});
        }
    }
}
