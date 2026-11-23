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
    readonly property var currentSheet: systemPopup.visible ? systemPopup : calendar.visible ? calendar : batteryPopup.visible ? batteryPopup : connectivityPopup.visible ? connectivityPopup : controlPopup.visible ? controlPopup : null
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
            activeTab: systemPopup.visible ? systemPopup.tab : ""
            onRequested: key => { calendar.visible = false; batteryPopup.visible = false; connectivityPopup.visible = false; controlPopup.visible = false; systemPopup.open(key); }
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
            expanded: calendar.visible
            onClicked: { systemPopup.visible = false; batteryPopup.visible = false; connectivityPopup.visible = false; controlPopup.visible = false; calendar.visible = !calendar.visible; }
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
            activeView: batteryPopup.visible ? "battery" : connectivityPopup.visible ? "connectivity" : Power.visible && Power.screen === root.screen ? "power" : controlPopup.visible ? (controlPopup.view === "audio" ? controlPopup.source : controlPopup.view) : ""
            onRequested: view => {
                calendar.visible = false; systemPopup.visible = false;
                if (view !== "battery") batteryPopup.visible = false;
                if (view !== "connectivity") connectivityPopup.visible = false;
                // Now playing and audio open the same media & audio sheet.
                if (view === "power") { controlPopup.visible = false; Power.toggle(root.screen); }
                else if (view === "battery") { controlPopup.visible = false; batteryPopup.visible = !batteryPopup.visible; }
                else if (view === "connectivity") { controlPopup.visible = false; connectivityPopup.visible = !connectivityPopup.visible; }
                else controlPopup.open(view);
            }
        }
    }
    SystemPopup {
        id: systemPopup
        panel: root
        // Sheets of the side islands sit flush with their island's outer edge.
        anchor.rect.x: leftIsland.x
        origin: Item.TopLeft
    }
    CalendarPopup {
        id: calendar
        now: root.now
        panel: root
        anchor.rect.x: (root.width - width) / 2
    }
    ControlsPopup {
        id: controlPopup
        panel: root
        anchor.rect.x: rightIsland.x + rightIsland.width - width
        origin: Item.TopRight
    }
    BatteryPopup {
        id: batteryPopup
        panel: root
        anchor.rect.x: rightIsland.x + rightIsland.width - width
        origin: Item.TopRight
    }
    ConnectivityPopup {
        id: connectivityPopup
        panel: root
        anchor.rect.x: rightIsland.x + rightIsland.width - width
        origin: Item.TopRight
    }
    // `qs ipc call mixer toggle`: the focused screen's bar opens or closes the mixer.
    Connections {
        target: Mixer
        function onToggleRequested(): void {
            const focused = Hyprland.focusedMonitor;
            if (!focused || focused.name === root.screen.name) controls.requested("audio");
        }
    }
    // `qs ipc call notifications toggle`: the focused screen's bar opens or closes the control centre.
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
        function closeCalendar(): void { calendar.visible = false; systemPopup.visible = false; }
        // Opens a sheet as its bar control would: calendar, battery, connectivity (or its network / bluetooth list), media, audio, notifications.
        function open(name: string): void { if (name === "bluetooth" || name === "network") { if (!connectivityPopup.visible) controls.requested("connectivity"); connectivityPopup.section = name; } else if (name === "calendar") clockDisplay.clicked(); else if (["CPU", "GPU", "MEM", "DSK"].includes(name)) telemetry.requested(name); else controls.requested(name); }
        function closeControls(): void { batteryPopup.visible = false; connectivityPopup.visible = false; controlPopup.visible = false; }
        function inspect(): string {
            return JSON.stringify({screen: root.screen.name, renderer: ({[GraphicsInfo.Software]: "software", [GraphicsInfo.OpenGL]: "opengl", [GraphicsInfo.Vulkan]: "vulkan"})[leftIsland.GraphicsInfo.api] || String(leftIsland.GraphicsInfo.api), lua: Hyprland.usingLua,
                width: root.width, height: root.height, centers: ["notifications","media","audio","connectivity","battery","power"].reduce((result, v) => { result[v] = root.margins.left + rightIsland.x + controls.x + controls.centerFor(v); return result; }, {}), clockCenter: centerIsland.x + centerIsland.width / 2 + root.margins.left,
                leftWidth: leftIsland.width, rightWidth: rightIsland.width,
                workspace: workspaces.active ? workspaces.active.id : null, focused: Hyprland.focusedWorkspace ? Hyprland.focusedWorkspace.id : null,
                slots: workspaces.workspaces.map(w => ({id: w.id, windows: w.toplevels.values.length, urgent: w.urgent})),
                indicator: workspaces.indicatorState(),
                calendar: {visible: calendar.visible, month: calendar.monthIso, selected: calendar.selectedIso, pickingYear: calendar.pickingYear, keyboardFocus: calendar.hasKeyboardFocus, grabActive: calendar.grabActive},
                theme: Theme.inspection(),
                readings: {cpu: Metrics.cpu, gpu: Metrics.gpu, memory: Metrics.memory, disk: Metrics.disk,
                    cpuHint: Metrics.cpuHint, gpuHint: Metrics.gpuHint, memoryHint: Metrics.memoryHint, diskHint: Metrics.diskHint, cpuSeverity: Metrics.cpuSeverity,
                    volume: Audio.output.value, brightness: Brightness.value, battery: Battery.value},
                controls: {visible: controlPopup.visible, view: controlPopup.view, grabActive: controlPopup.grabActive,
                    keyboardFocus: controlPopup.hasKeyboardFocus, height: controlPopup.height,
                    output: {available: Audio.output.available, id: Audio.sink ? Audio.sink.id : null, volume: Audio.output.volume, muted: Audio.output.muted},
                    input: {available: Audio.input.available, id: Audio.source ? Audio.source.id : null, volume: Audio.input.volume, muted: Audio.input.muted},
                    brightness: {available: Brightness.available, raw: Brightness.actual, maximum: Brightness.maximum, busy: Brightness.busy, error: Brightness.error},
                    battery: {available: Battery.available, percent: Battery.percent, status: Battery.status, severity: Battery.severity, icon: Battery.icon,
                        limit: Battery.limit, limitPath: Battery.limitPath, fullCharge: Battery.fullCharge}},
                media: {barVisible: Media.playing, barWidth: controls.mediaWidth, offset: controls.mediaOffset, visible: controlPopup.visible && controlPopup.view === "audio" && controlPopup.source === "media", grabActive: controlPopup.grabActive, title: Media.title, artist: Media.artist,
                    status: Media.status, selected: Media.player ? Media.player.dbusName : "", preferred: Media.preferredName,
                    players: Media.players.map(p => ({name: p.dbusName, identity: p.identity, playing: p.isPlaying,
                        previous: p.canGoPrevious, next: p.canGoNext, toggle: p.canTogglePlaying}))},
                power: { visible: Power.visible, screen: Power.screen ? Power.screen.name : null, busy: Power.busy },
                batteryPanel: {visible: batteryPopup.visible, grabActive: batteryPopup.grabActive, selected: batteryPopup.visible ? Performance.selected : "", supported: batteryPopup.visible ? ["power-saver","balanced","performance"].filter(k => Performance.supported(k)) : []},
                connectivity: {visible: connectivityPopup.visible, grabActive: connectivityPopup.grabActive, available: Connectivity.available, connected: Connectivity.connected, wifiEnabled: Connectivity.wifiEnabled, strength: Connectivity.strength, networks: Connectivity.networks.length, bluetoothAvailable: !!Connectivity.adapter, bluetoothConnected: Connectivity.bluetoothConnected, bluetoothListed: Connectivity.bluetoothListed.map(d => d.name + (d.paired ? " (paired)" : "")), bluetoothAll: Connectivity.bluetoothDevices.length, scanning: Connectivity.scanning, discovering: Connectivity.discovering},
                notifications: {count: Notifications.count, dnd: Notifications.dnd, visible: controlPopup.notificationsShown, popups: Notifications.popupsShown},
                time: Qt.formatDateTime(root.now, "yyyy-MM-dd HH:mm:ss")});
        }
    }
}
