pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Networking

// Settings' Network page, in cards:
// - Ethernet, while a cable is plugged in: its state and speed; the network on it opens its page.
// - Wi-Fi: its switch, and the network in use with its speed, which opens its page.
// - Available networks (↻ beside the title): every network nearby, saved or not, strongest
//   first. A click joins (WifiJoin): a new one secured by a password opens its password beneath
//   it; a join that fails says so there.
// - Saved networks: the saved ones out of range, faded, last used first; a click shows Forget.
// The network in use has a page of its own (NetworkDetails), pushed in from the right; Settings
// shows `crumb` in its title and calls back() for its ‹ and Escape. The control centre's Wi-Fi
// panel keeps the quick part and opens that page through Connectivity.inUsePageRequested.
Item {
    id: root
    property Item keyScope: null
    readonly property color sheetTone: Theme.palette.toneConnectivity

    // The saved network whose page is open, or "" on the main page; `builtUuid` keeps its page
    // built while it slides out.
    property string openUuid: ""
    property string builtUuid: ""
    readonly property var openNetwork: SavedNetworks.find(openUuid)
    readonly property string crumb: openNetwork ? openNetwork.ssid || openNetwork.name : ""
    // Only a network in use has a page.
    function open(uuid: string): void {
        const network = SavedNetworks.find(uuid);
        if (!network || !network.active || uuid === openUuid) return;
        forgetPick = "";
        mainPage.leave(1); detailsPage.arrive(1);
        builtUuid = uuid; openUuid = uuid;
    }
    function back(): bool {
        if (!openUuid) return false;
        detailsPage.leave(-1); mainPage.arrive(-1);
        openUuid = "";
        return true;
    }
    // Its page closes once the network is no longer in use (disconnected, forgotten, out of
    // range).
    readonly property bool openGone: openUuid.length > 0 && SavedNetworks.loaded && !(openNetwork && openNetwork.active)
    onOpenGoneChanged: if (openGone) back()

    // The Wi-Fi panel's ask to open the Wi-Fi network in use: answered once the saved networks
    // are known.
    readonly property var wifiInUse: SavedNetworks.wifi.find(n => n.active) || null
    property bool inUseAsked: false
    function answerInUse(): void {
        if (!inUseAsked || !SavedNetworks.loaded) return;
        inUseAsked = false;
        if (wifiInUse) open(wifiInUse.uuid);
    }
    function takeRequest(): void {
        if (!Connectivity.inUsePageRequested) return;
        Connectivity.inUsePageRequested = false;
        inUseAsked = true;
        answerInUse();
    }
    onWifiInUseChanged: answerInUse()
    Connections {
        target: Connectivity
        function onInUsePageRequestedChanged(): void { root.takeRequest(); }
    }
    Connections {
        target: SavedNetworks
        function onLoadedChanged(): void { root.answerInUse(); }
    }

    // It scans while on screen (Settings' window on a workspace shown), starting with a scan the
    // way ↻ does.
    readonly property bool onScreen: Settings.onScreen
    property bool scanHeld: false
    function holdScan(on: bool): void {
        if (on === scanHeld) return;
        scanHeld = on;
        Connectivity.scanWatchers += on ? 1 : -1;
        if (on) Connectivity.rescanWifi();
    }
    onOnScreenChanged: holdScan(onScreen)
    Component.onCompleted: {
        SavedNetworks.watchers++;
        holdScan(onScreen);
        mainPage.show();
        sortAvailable();
        takeRequest();
    }
    Component.onDestruction: { SavedNetworks.watchers--; holdScan(false); }

    WifiJoin { id: join }
    readonly property var current: Connectivity.wifiEnabled ? Connectivity.wifiActive : null
    // The networks nearby, strongest first. The list is replaced only when its order or members
    // change, and not reordered while a password is being typed into one of its rows (a new list
    // builds its rows again, losing what was typed).
    readonly property var nearby: Connectivity.wifiEnabled ? Connectivity.networks.filter(n => !n.connected)
        .sort((a, b) => b.signalStrength - a.signalStrength || a.name.localeCompare(b.name)) : []
    property var available: []
    function sortAvailable(): void {
        const same = (a, b) => a.length === b.length && a.every((n, i) => n === b[i]);
        if (same(nearby, available)) return;
        if (join.asking && nearby.length === available.length && nearby.every(n => available.includes(n))) return;
        available = nearby;
    }
    onNearbyChanged: sortAvailable()
    Connections {
        target: join
        function onAskingChanged(): void { root.sortAvailable(); }
    }
    function uuidsOf(network: var): var { return network ? Array.from(network.nmSettings).filter(s => !!s).map(s => s.uuid) : []; }
    readonly property var outOfRange: {
        let inRange = [];
        for (const network of Connectivity.networks) inRange = inRange.concat(uuidsOf(network));
        return SavedNetworks.wifi.filter(n => !n.active && !inRange.includes(n.uuid)).sort((a, b) => b.timestamp - a.timestamp);
    }
    readonly property var port: Connectivity.devices.find(d => d.type === DeviceType.Wired) || null
    readonly property var wiredNetwork: SavedNetworks.wired.find(n => n.active) || null
    // The saved network whose Forget shows, and why forgetting one failed.
    property string forgetPick: ""
    property string forgetError: ""

    width: parent ? parent.width : 0
    implicitHeight: openUuid ? detailsPage.height : mainPage.height
    // A click on the page's empty space takes Forget back and leaves a field.
    TapHandler { onTapped: { root.forgetPick = ""; if (root.keyScope) root.keyScope.forceActiveFocus(); } }

    SheetPage {
        id: mainPage
        width: parent.width; height: mainColumn.implicitHeight
        Column {
            id: mainColumn
            width: parent.width
            spacing: 22

            SettingsCard {
                visible: !!root.port && root.port.hasLink
                SettingsRow {
                    readonly property bool connected: !!root.port && root.port.connected && !!root.wiredNetwork
                    divider: false
                    symbol: "devices/network-wired"
                    title: "Ethernet"; titleColor: Theme.palette.bright
                    subtitle: !root.port ? "" : !connected ? "Not connected"
                        : Metrics.linkSpeed(root.port.linkSpeed)
                    chevron: connected
                    clickable: connected
                    onClicked: root.open(root.wiredNetwork.uuid)
                }
            }

            SettingsCard {
                SettingsRow {
                    divider: false
                    title: "Wi-Fi"; titleColor: Theme.palette.bright
                    ToggleSwitch {
                        accent: root.sheetTone
                        checkable: false
                        checked: Connectivity.wifiEnabled
                        enabled: Connectivity.wifiUsable
                        Accessible.name: "Wi-Fi" + (checked ? " · on" : " · off")
                        onClicked: Connectivity.setWifi(!Connectivity.wifiEnabled)
                    }
                }
                // The network in use: a large row that opens its page.
                Item {
                    id: inUse
                    function activate(): void { if (root.wifiInUse) root.open(root.wifiInUse.uuid); }
                    visible: !!root.current
                    width: parent.width; height: visible ? 60 : 0
                    activeFocusOnTab: visible
                    Keys.onReturnPressed: activate()
                    Keys.onEnterPressed: activate()
                    Keys.onSpacePressed: activate()
                    Accessible.role: Accessible.Button
                    Accessible.name: (root.current ? root.current.name : "") + " · connected · details"
                    Rectangle { x: 14; width: parent.width - 28; height: 1; color: Theme.fade(Theme.palette.text, .06) }
                    Rectangle {
                        anchors.fill: parent; anchors.margins: 4; anchors.topMargin: 3
                        radius: Theme.controlRadius
                        color: Theme.fade(Theme.palette.text, inUseHover.hovered ? Theme.hoverAlpha : 0)
                        border.width: inUse.activeFocus ? Theme.focusWidth : 0
                        border.color: Theme.palette.focus
                        Behavior on color { ColorAnimation { duration: Theme.motionFast } }
                    }
                    NetworkSummary {
                        anchors.fill: parent; anchors.leftMargin: 10; anchors.rightMargin: 10
                        strength: root.current ? root.current.signalStrength : 0
                        name: root.current ? root.current.name : ""
                        primary: !Connectivity.wired
                        SymbolIcon { anchors.verticalCenter: parent.verticalCenter; width: 12; height: 12; name: "local/caret-right"; ink: Theme.palette.muted }
                    }
                    HoverHandler { id: inUseHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler { gesturePolicy: TapHandler.ReleaseWithinBounds; onTapped: inUse.activate() }
                }
            }

            SettingsCard {
                title: "Available networks"
                visible: Connectivity.wifiEnabled
                trailing: Component {
                    RefreshButton {
                        keyScope: root.keyScope
                        busy: Connectivity.rescanning || Connectivity.scanning && !Connectivity.networks.length
                        hint: "Look for networks"
                        onClicked: Connectivity.rescanWifi()
                    }
                }
                // Nothing nearby (yet): the group still holds ↻, and says so.
                SettingsRow {
                    visible: root.available.length === 0
                    divider: false
                    title: Connectivity.scanning ? "Looking for networks…" : "No networks found"
                    titleColor: Theme.palette.muted
                }
                Repeater {
                    model: root.available
                    delegate: Column {
                        id: entry
                        required property var modelData
                        required property int index
                        readonly property bool asking: join.asking === modelData
                        readonly property bool failedHere: join.failed === modelData && join.error.length > 0 && !asking
                        width: parent.width
                        SettingsRow {
                            divider: entry.index > 0
                            strength: Math.max(.01, entry.modelData.signalStrength)
                            title: entry.modelData.name || "Hidden network"
                            clickable: true
                            selected: entry.asking
                            busy: entry.modelData.stateChanging
                            onClicked: entry.asking ? join.cancel() : join.choose(entry.modelData)
                            SymbolIcon {
                                visible: !entry.modelData.known && join.canUsePassword(entry.modelData)
                                width: 13; height: 13
                                name: "local/lock"; ink: Theme.palette.muted
                            }
                        }
                        // Its password, beneath it.
                        Reveal {
                            shown: entry.asking
                            // Opened again after a wrong password: rimmed in the warning colour.
                            onShownChanged: {
                                if (shown) Qt.callLater(() => { password.invalid = join.failed === entry.modelData && join.error.length > 0; password.forceActiveFocus(); });
                                else { password.clear(); reveal.checked = false; }
                            }
                            RowLayout {
                                x: 44; width: parent.width - 44 - 10; height: 46
                                spacing: 8
                                InputField {
                                    id: password
                                    Layout.fillWidth: true
                                    echoMode: reveal.checked ? TextInput.Normal : TextInput.Password
                                    rightPadding: 38
                                    Accessible.name: "Password for " + entry.modelData.name
                                    onAccepted: join.submit(text)
                                    Keys.onEscapePressed: join.cancel()
                                    // Shows or hides what is typed.
                                    ControlButton {
                                        id: reveal
                                        anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter
                                        implicitWidth: 28; implicitHeight: 28; padding: 4
                                        checkable: true
                                        focusPolicy: Qt.NoFocus
                                        symbol: checked ? "local/eye-slash" : "local/eye"
                                        ink: Theme.palette.muted
                                        Accessible.name: checked ? "Hide password" : "Show password"
                                    }
                                }
                                ControlButton { text: "Cancel"; onClicked: join.cancel() }
                                TonalButton {
                                    label: "Connect"; tone: root.sheetTone
                                    enabled: join.fits(entry.modelData, password.text)
                                    opacity: enabled ? 1 : Theme.disabledOpacity
                                    onClicked: join.submit(password.text)
                                }
                            }
                        }
                        UiText {
                            x: 44; width: parent.width - 44 - 14; bottomPadding: 10
                            visible: entry.failedHere
                            text: join.error; color: Theme.palette.warning; wrapMode: Text.Wrap
                        }
                    }
                }
            }

            SettingsCard {
                title: "Saved networks"
                error: root.forgetError
                visible: root.outOfRange.length > 0
                Repeater {
                    model: root.outOfRange
                    delegate: SettingsRow {
                        id: savedRow
                        required property var modelData
                        required property int index
                        divider: index > 0
                        strength: 0
                        title: modelData.ssid || modelData.name
                        faded: true
                        clickable: true
                        selected: root.forgetPick === modelData.uuid
                        onClicked: { root.forgetError = ""; root.forgetPick = selected ? "" : modelData.uuid; }
                        TonalButton {
                            visible: savedRow.selected
                            label: "Forget"
                            tone: Theme.palette.critical
                            Accessible.name: "Forget " + savedRow.title
                            onClicked: {
                                root.forgetPick = "";
                                SavedNetworks.forget(savedRow.modelData.uuid, (ok, message) => { if (!ok) root.forgetError = message; });
                            }
                        }
                    }
                }
            }
        }
    }

    SheetPage {
        id: detailsPage
        width: parent.width; height: details.item ? details.item.implicitHeight : 0
        onGone: if (!root.openUuid) root.builtUuid = ""
        Loader {
            id: details
            width: parent.width
            active: root.builtUuid.length > 0
            sourceComponent: NetworkDetails { uuid: root.builtUuid; keyScope: root.keyScope }
        }
    }
}
