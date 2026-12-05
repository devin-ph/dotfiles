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
    readonly property var currentSheet: [systemPopup, calendar, rightSheet].find(sheet => sheet.shown) || null
    // A sheet grows from the control that opened it: `x` in the bar's coordinates.
    function aim(sheet: var, x: real): void { sheet.originX = x - sheet.anchor.rect.x; }
    function clusterCenter(view: string): real { return rightIsland.x + controls.x + controls.centerFor(view); }
    // Opens the control centre on a panel (IPC and `mixer toggle`): network, bluetooth, output, input, display, battery.
    function openPanel(name: string): void {
        calendar.dismiss(); systemPopup.dismiss();
        if (!rightSheet.shown) aim(rightSheet, clusterCenter("controlcentre"));
        rightSheet.show(name);
    }
    // A right-island control: a second click on the sheet it shows closes it; with another of the
    // three showing, its sheet slides in on the same glass; with none, the glass grows from it.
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
    // Only the three islands accept input; every transparent gap passes through.
    mask: Region {
        Region { item: leftIsland }
        Region { item: centerIsland }
        Region { item: rightIsland }
    }
    GlassSurface {
        id: leftIsland
        anchors.left: parent.left
        // The workspace dots sit 6 px further in than the controls, as their slots carry half a gap each.
        width: Theme.islandPad * 2 + telemetry.width + workspaces.width + 12
        height: Theme.barHeight
        // No Behavior: the workspace indicator animates its own width every frame, so the island
        // follows it exactly instead of lagging behind it.
        Telemetry {
            id: telemetry; x: Theme.islandPad
            activeTab: systemPopup.shown ? systemPopup.tab : ""
            onRequested: key => { calendar.dismiss(); rightSheet.dismiss(); root.aim(systemPopup, leftIsland.x + telemetry.x + telemetry.centerFor(key)); systemPopup.open(key); }
        }
        WorkspaceIndicator { id: workspaces; x: Theme.islandPad + telemetry.width + 6; screen: root.screen }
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
            onClicked: { systemPopup.dismiss(); rightSheet.dismiss(); calendar.toggle(); }
        }
    }
    GlassSurface {
        id: rightIsland
        anchors.right: parent.right
        // Width follows the controls, which animate their own changes (MediaButton.reveal).
        width: controls.implicitWidth + Theme.islandPad * 2; height: Theme.barHeight
        ControlCluster {
            id: controls
            anchors.centerIn: parent
            activeView: Power.visible && Power.screen === root.screen ? "power"
                : rightSheet.shown ? rightSheet.sheet : ""
            onRequested: view => {
                calendar.dismiss(); systemPopup.dismiss();
                if (view === "power") { rightSheet.dismiss(); Power.toggle(root.screen); }
                // The cluster always leads to the main page: from a panel it goes back first.
                else if (view === "controlcentre") root.toggleRight(view, "");
                else if (view === "media" || view === "notifications") root.toggleRight(view, view);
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
    RightSheet {
        id: rightSheet
        panel: root
        anchor.rect.x: rightIsland.x + rightIsland.width - width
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
        function closeCalendar(): void { calendar.dismiss(); systemPopup.dismiss(); }
        // Opens a sheet as its bar control would: calendar, a metric (CPU, GPU, MEM, DSK), controlcentre, media, notifications;
        // or a control centre panel: network, bluetooth, output, input, display, battery (connectivity, sound, audio and devices map onto them).
        function open(name: string): void {
            const panel = ({network: "network", connectivity: "network", bluetooth: "bluetooth", sound: "output", audio: "output", devices: "output", output: "output", input: "input", microphone: "input", display: "display", battery: "battery"})[name];
            if (panel) root.openPanel(panel);
            else if (name === "calendar") clockDisplay.clicked();
            else if (["CPU", "GPU", "MEM", "DSK"].includes(name)) telemetry.requested(name);
            else controls.requested(name);
        }
        function closeControls(): void { rightSheet.dismiss(); }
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
                        limit: Battery.limit, limitPath: Battery.limitPath, limitOn: Battery.limitOn, limitWanted: Battery.limitWanted, limitError: Battery.limitError,
                        health: Battery.health, capacity: Battery.capacity, designCapacity: Battery.designCapacity, model: Battery.model, warning: Battery.warning}},
                media: {barVisible: Media.playing, tone: String(Media.tone), barWidth: controls.mediaWidth, offset: controls.mediaOffset, visible: rightSheet.shown && rightSheet.page === "media", grabActive: rightSheet.grabActive, keyboardFocus: rightSheet.hasKeyboardFocus, height: rightSheet.height,
                    lyrics: rightSheet.lyricsShown, lyricsResult: (Lyrics.resultFor(rightSheet.player) || {kind: ""}).kind, title: Media.title, artist: Media.artist,
                    status: Media.status, selected: Media.player ? Media.player.dbusName : "",
                    players: Media.players.map(p => ({name: p.dbusName, identity: p.identity, playing: p.isPlaying,
                        previous: p.canGoPrevious, next: p.canGoNext, toggle: p.canTogglePlaying}))},
                power: { visible: Power.visible, screen: Power.screen ? Power.screen.name : null, busy: Power.busy },
                nightLight: {available: NightLight.available, on: NightLight.on, schedule: NightLight.schedule, place: NightLight.place,
                    night: NightLight.night, detail: NightLight.detail, hours: NightLight.hours},
                batteryPanel: {visible: rightSheet.shown && rightSheet.page === "battery", health: Battery.health, supported: ["power-saver","balanced","performance"].filter(k => Performance.supported(k))},
                connectivity: {visible: rightSheet.shown && ["network", "bluetooth"].includes(rightSheet.page), section: rightSheet.page, available: Connectivity.available, connected: Connectivity.connected, wifiEnabled: Connectivity.wifiEnabled, strength: Connectivity.strength, networks: Connectivity.networks.length, bluetoothAvailable: !!Connectivity.adapter, bluetoothConnected: Connectivity.bluetoothConnected, bluetoothListed: Connectivity.bluetoothListed.map(d => d.name + (d.paired ? " (paired)" : "")), bluetoothAll: Connectivity.bluetoothDevices.length, scanning: Connectivity.scanning, discovering: Connectivity.discovering},
                notifications: {count: Notifications.count, dnd: Notifications.dnd, visible: rightSheet.shown && rightSheet.page === "notifications", grabActive: rightSheet.grabActive, keyboardFocus: rightSheet.hasKeyboardFocus, height: rightSheet.height, popups: Notifications.popupsShown},
                time: Qt.formatDateTime(root.now, "yyyy-MM-dd HH:mm:ss")});
        }
    }
}
