import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import Quickshell.Wayland

PanelWindow {
    id: root
    required property date now
    anchors { top: true; left: true; right: true }
    margins { top: 8; left: 10; right: 10 }
    implicitHeight: Theme.barHeight
    // Three anchors: Auto reserves the bar height plus its 8 px top margin.
    exclusionMode: ExclusionMode.Auto
    focusable: false
    // A Hyprland grab admits both the popup and its anchor surface. Route any
    // keyboard input delivered to the bar to the sheet's remembered control.
    readonly property var currentSheet: [systemPopup, calendar, controlCentre, notificationSheet, mediaSheet].find(sheet => sheet.shown) || null
    // The sheets of the right island: one shows at a time.
    function dismissRight(except: var): void {
        for (const sheet of [controlCentre, notificationSheet, mediaSheet]) if (sheet !== except) sheet.dismiss();
    }
    // A sheet grows from the control that opened it: `x` in the bar's coordinates.
    function aim(sheet: var, x: real): void { sheet.originX = x - sheet.anchor.rect.x; }
    function clusterCenter(view: string): real { return rightIsland.x + controls.x + controls.centerFor(view); }
    // Opens the control centre on a panel (IPC and `mixer toggle`): network, bluetooth, sound, battery.
    function openPanel(name: string): void {
        calendar.dismiss(); systemPopup.dismiss();
        dismissRight(controlCentre);
        if (!controlCentre.shown) aim(controlCentre, clusterCenter("controlcentre"));
        controlCentre.openPanel(name);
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
    // Only the three islands accept input; every transparent gap passes through.
    mask: Region {
        Region { item: leftIsland }
        Region { item: centerIsland }
        Region { item: rightIsland }
    }
    GlassSurface {
        id: leftIsland
        anchors.left: parent.left
        width: telemetry.width + workspaces.width + Theme.barInset * 2 + Theme.headerGap
        height: Theme.barHeight
        // No Behavior: the workspace indicator animates its own width every frame, so the island
        // follows it exactly instead of lagging behind it.
        Telemetry {
            id: telemetry; x: Theme.barInset
            activeTab: systemPopup.shown ? systemPopup.tab : ""
            onRequested: key => { calendar.dismiss(); root.dismissRight(null); root.aim(systemPopup, leftIsland.x + telemetry.x + telemetry.centerFor(key)); systemPopup.open(key); }
        }
        WorkspaceIndicator { id: workspaces; x: Theme.barInset + telemetry.width + Theme.headerGap; screen: root.screen }
    }
    GlassSurface {
        id: centerIsland
        anchors.horizontalCenter: parent.horizontalCenter
        width: clockDisplay.width; height: Theme.barHeight
        ClockDisplay {
            id: clockDisplay
            anchors.centerIn: parent
            now: root.now
            expanded: calendar.shown
            onClicked: { systemPopup.dismiss(); root.dismissRight(null); calendar.toggle(); }
        }
    }
    GlassSurface {
        id: rightIsland
        anchors.right: parent.right
        // Width follows the controls, which animate their own changes (MediaButton.reveal).
        width: controls.implicitWidth + Theme.barInset * 2; height: Theme.barHeight
        ControlCluster {
            id: controls
            anchors.centerIn: parent
            // What a panel's sheet belongs to lights up with the control centre.
            activeView: Power.visible && Power.screen === root.screen ? "power"
                : notificationSheet.shown ? "notifications" : mediaSheet.shown ? "media"
                : controlCentre.shown ? "controlcentre" : ""
            onRequested: view => {
                calendar.dismiss(); systemPopup.dismiss();
                if (view === "power") { root.dismissRight(null); Power.toggle(root.screen); }
                // The cluster always leads to the main page: from a panel it goes back first.
                else if (view === "controlcentre") {
                    root.dismissRight(controlCentre);
                    if (controlCentre.shown && controlCentre.page) controlCentre.back();
                    else if (controlCentre.shown) controlCentre.dismiss();
                    else { root.aim(controlCentre, root.clusterCenter("controlcentre")); controlCentre.present(); }
                } else if (view === "media") {
                    root.dismissRight(mediaSheet);
                    root.aim(mediaSheet, root.clusterCenter(view));
                    mediaSheet.open();
                } else if (view === "notifications") {
                    root.dismissRight(notificationSheet);
                    root.aim(notificationSheet, root.clusterCenter(view));
                    notificationSheet.toggle();
                }
            }
        }
    }
    SystemPopup {
        id: systemPopup
        panel: root
        // Sheets of the side islands sit flush with their island's outer edge.
        anchor.rect.x: leftIsland.x
    }
    CalendarPopup {
        id: calendar
        now: root.now
        panel: root
        anchor.rect.x: (root.width - width) / 2
    }
    ControlCentre {
        id: controlCentre
        panel: root
        anchor.rect.x: rightIsland.x + rightIsland.width - width
    }
    NotificationSheet {
        id: notificationSheet
        panel: root
        anchor.rect.x: rightIsland.x + rightIsland.width - width
    }
    MediaSheet {
        id: mediaSheet
        panel: root
        anchor.rect.x: rightIsland.x + rightIsland.width - width
    }
    // `qs ipc call mixer toggle`: the focused screen's bar opens or closes the sound controls.
    Connections {
        target: Mixer
        function onToggleRequested(): void {
            const focused = Hyprland.focusedMonitor;
            if (focused && focused.name !== root.screen.name) return;
            if (controlCentre.shown && controlCentre.page === "output") controlCentre.dismiss();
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
        function closeCalendar(): void { calendar.dismiss(); systemPopup.dismiss(); }
        // Opens a sheet as its bar control would: calendar, a metric (CPU, GPU, MEM, DSK), controlcentre, media, notifications;
        // or a control centre panel: network, bluetooth, output, input, battery (connectivity, sound, audio and devices map onto them).
        function open(name: string): void {
            const panel = ({network: "network", connectivity: "network", bluetooth: "bluetooth", sound: "output", audio: "output", devices: "output", output: "output", input: "input", microphone: "input", battery: "battery"})[name];
            if (panel) root.openPanel(panel);
            else if (name === "calendar") clockDisplay.clicked();
            else if (["CPU", "GPU", "MEM", "DSK"].includes(name)) telemetry.requested(name);
            else controls.requested(name);
        }
        function closeControls(): void { root.dismissRight(null); }
        function inspect(): string {
            return JSON.stringify({screen: root.screen.name, renderer: ({[GraphicsInfo.Software]: "software", [GraphicsInfo.OpenGL]: "opengl", [GraphicsInfo.Vulkan]: "vulkan"})[leftIsland.GraphicsInfo.api] || String(leftIsland.GraphicsInfo.api), lua: Hyprland.usingLua,
                width: root.width, height: root.height, centers: ["notifications","media","audio","connectivity","battery","controlcentre","power"].reduce((result, v) => { result[v] = root.margins.left + rightIsland.x + controls.x + controls.centerFor(v); return result; }, {}), clockCenter: centerIsland.x + centerIsland.width / 2 + root.margins.left,
                leftWidth: leftIsland.width, rightWidth: rightIsland.width,
                workspace: workspaces.active ? workspaces.active.id : null, focused: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : null,
                slots: workspaces.workspaces.map(w => ({id: w.id, windows: w.toplevels.values.length, urgent: w.urgent})),
                indicator: workspaces.indicatorState(),
                calendar: {visible: calendar.shown, month: calendar.monthIso, selected: calendar.selectedIso, pickingYear: calendar.pickingYear, keyboardFocus: calendar.hasKeyboardFocus, grabActive: calendar.grabActive},
                theme: Theme.inspection(),
                readings: {cpu: Metrics.cpu, gpu: Metrics.gpu, memory: Metrics.memory, disk: Metrics.disk,
                    cpuHint: Metrics.cpuHint, gpuHint: Metrics.gpuHint, memoryHint: Metrics.memoryHint, diskHint: Metrics.diskHint, cpuSeverity: Metrics.cpuSeverity,
                    volume: Mixer.reading(Mixer.defaultSink), brightness: Brightness.value, battery: Battery.value},
                controlCentre: {visible: controlCentre.shown, grabActive: controlCentre.grabActive, keyboardFocus: controlCentre.hasKeyboardFocus,
                    height: controlCentre.height, originX: controlCentre.originX, lit: controls.lit, panel: controlCentre.page,
                    wifi: {on: Connectivity.wifiEnabled, busy: Connectivity.wifiBusy, detail: Connectivity.wifiDetail},
                    bluetooth: {on: Connectivity.bluetoothOn, busy: Connectivity.bluetoothBusy, detail: Connectivity.bluetoothDetail},
                    battery: {available: Battery.available, value: Battery.value, estimate: Battery.estimate},
                    profile: Performance.selected},
                controls: {
                    output: Mixer.entry(Mixer.defaultSink),
                    input: Mixer.entry(Mixer.defaultSource),
                    brightness: {available: Brightness.available, raw: Brightness.actual, maximum: Brightness.maximum, busy: Brightness.busy, error: Brightness.error},
                    battery: {available: Battery.available, percent: Battery.percent, status: Battery.status, severity: Battery.severity, icon: Battery.icon,
                        limit: Battery.limit, limitPath: Battery.limitPath, limitOn: Battery.limitOn, limitWanted: Battery.limitWanted}},
                media: {barVisible: Media.playing, barWidth: controls.mediaWidth, offset: controls.mediaOffset, visible: mediaSheet.shown, grabActive: mediaSheet.grabActive, keyboardFocus: mediaSheet.hasKeyboardFocus, height: mediaSheet.height,
                    lyrics: mediaSheet.lyricsShown, lyricsResult: (Lyrics.resultFor(mediaSheet.player) || {kind: ""}).kind, title: Media.title, artist: Media.artist,
                    status: Media.status, selected: Media.player ? Media.player.dbusName : "",
                    players: Media.players.map(p => ({name: p.dbusName, identity: p.identity, playing: p.isPlaying,
                        previous: p.canGoPrevious, next: p.canGoNext, toggle: p.canTogglePlaying}))},
                power: { visible: Power.visible, screen: Power.screen ? Power.screen.name : null, busy: Power.busy },
                batteryPanel: {visible: controlCentre.shown && controlCentre.page === "battery", health: Battery.health, supported: ["power-saver","balanced","performance"].filter(k => Performance.supported(k))},
                connectivity: {visible: controlCentre.shown && ["network", "bluetooth"].includes(controlCentre.page), section: controlCentre.page, available: Connectivity.available, connected: Connectivity.connected, wifiEnabled: Connectivity.wifiEnabled, strength: Connectivity.strength, networks: Connectivity.networks.length, bluetoothAvailable: !!Connectivity.adapter, bluetoothConnected: Connectivity.bluetoothConnected, bluetoothListed: Connectivity.bluetoothListed.map(d => d.name + (d.paired ? " (paired)" : "")), bluetoothAll: Connectivity.bluetoothDevices.length, scanning: Connectivity.scanning, discovering: Connectivity.discovering},
                notifications: {count: Notifications.count, dnd: Notifications.dnd, visible: notificationSheet.shown, grabActive: notificationSheet.grabActive, keyboardFocus: notificationSheet.hasKeyboardFocus, height: notificationSheet.height, popups: Notifications.popupsShown},
                time: Qt.formatDateTime(root.now, "yyyy-MM-dd HH:mm:ss")});
        }
    }
}
