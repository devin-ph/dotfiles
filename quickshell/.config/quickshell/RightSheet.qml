pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import QtQuick.Effects
import Quickshell

// The right island's sheets on one glass: the control centre (from the cluster), the notification
// centre (from the bell) and the media sheet (from now playing). Opening one grows the glass from
// its control; with one open, another control slides its sheet in from that control's side (now
// playing, the cluster, the bell, left to right) while the glass springs to the new height and
// the bar's highlight moves along, so the three never show as two popups at once.
// The control centre's main page: the Wi-Fi and Bluetooth tiles, three levels (volume, microphone,
// brightness) each with a square beside it, then the battery and the performance profile. A tile's
// name, a square and the battery card push their panel in on the same glass. Every panel has one
// anatomy: ← and its name (with its radio's switch), its content, then its full tool where one exists.
// The media sheet: the media deck and the lyrics of what it shows, on its artwork blurred across the
// glass. The notification centre: its heading with Clear all, the history and do not disturb.
PopupSheet {
    id: root
    headed: false
    // The page on show: "" for the control centre's main page, a panel (network, bluetooth,
    // output, input, display, battery), "notifications" or "media".
    property string page: ""
    // Which of the three sheets that page belongs to (the bar's highlight follows it).
    readonly property string sheet: page === "notifications" || page === "media" ? page : "controlcentre"
    tone: sheet === "media" ? deckArt.tone : sheet === "notifications" ? Theme.palette.toneNotifications : Theme.palette.primary
    readonly property var player: deck.player
    // Whether the media page shows lyrics (for inspection).
    property bool lyricsShown: false
    // Asked for while the sheet is still closing, it reopens on that page.
    property string reopening: ""
    function show(name: string): void {
        if (name === "media" && page !== "media") { deck.reset(); UpNext.ask(); }
        page = name;
        if (shown) return;
        reopening = name; present(); reopening = "";
    }
    function openPanel(name: string): void { show(name); }
    // A panel's ← and Escape lead back to the main page; Escape on any other page closes the sheet.
    function back(): void { page = ""; }
    canGoBack: page !== "" && sheet === "controlcentre"
    onBackRequested: back()
    onVisibleChanged: if (!visible) page = reopening
    onOpened: { Performance.refresh(); Brightness.refresh(); Mixer.readPorts(); }
    // The media deck outlives the sheet's body, which is built afresh at each opening: built once,
    // it keeps its artwork and player, and the media page borrows it while the sheet shows.
    // The media sheet takes its colour from the shown track's artwork.
    ArtTone { id: deckArt; source: deck.art }
    Item {
        id: deckHome
        visible: false
        MediaDeck { id: deck; keyScope: root.keyScope }
    }
    backdrop: Item {
        Item {
            anchors.fill: parent
            opacity: root.page === "media" && ambient.ready ? .45 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.motionRow; easing.type: Easing.OutCubic } }
            visible: opacity > 0
            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true; maskSource: glassMask
                blurEnabled: true; blur: 1; blurMax: 48; saturation: -.7
                autoPaddingEnabled: false
            }
            CoverArt { id: ambient; anchors.fill: parent; anchors.margins: -40; source: deck.art; sourceSize: 128 }
        }
        Rectangle { id: glassMask; anchors.fill: parent; radius: Theme.sheetRadius; visible: false; layer.enabled: true }
    }
    sheetBody: Item {
        id: pages
        property Item current: mainPage
        property string currentName: ""
        readonly property real target: current ? current.implicitHeight : 0
        // The glass springs to the new height.
        Spring { id: glass; epsilon: .1 }
        property real from: 0
        implicitHeight: glass.value
        // The window never shrinks while the sheet is open: a popup resized smaller once the glass
        // has settled jerks on screen. Its clear part takes no input and Hyprland leaves it unblurred.
        property real peak: 0
        readonly property real reserveHeight: Math.ceil(Math.max(peak, target) * 1.01)
        onTargetChanged: { from = glass.value; peak = Math.max(peak, from, target); if (ready) glass.to(target, Theme.springs.move); else glass.jump(target); }
        property bool ready: false
        // Where each sheet's control sits on the bar, left to right.
        function rank(name: string): int { return name === "media" ? 0 : name === "notifications" ? 2 : 1; }
        function pageFor(name: string, out: Item): Item {
            if (name === "") return mainPage;
            if (name === "media") return mediaPage;
            if (name === "notifications") return notificationsPage;
            const slot = slots.itemAt(out === slots.itemAt(0) ? 1 : 0);
            slot.name = name;
            return slot;
        }
        Component.onCompleted: {
            current = pageFor(root.page, null);
            currentName = root.page;
            current.show();
            glass.jump(target);
            ready = true;
        }
        // The rows the sheet brings in one by one as it opens.
        readonly property var rows: current === mainPage ? Array.from(stack.children) : current.rows
        Connections {
            target: root
            function onPageChanged(): void {
                if (!pages.ready) return;
                const out = pages.current, was = pages.currentName, name = root.page;
                if (was === name) return;
                // Between the three sheets, from the pressed control's side; within the control
                // centre, a panel deeper from the right and the main page back from the left.
                const direction = pages.rank(name) !== pages.rank(was) ? (pages.rank(name) > pages.rank(was) ? 1 : -1) : name ? 1 : -1;
                const into = pages.pageFor(name, out);
                out.leave(direction);
                into.arrive(direction);
                pages.current = into;
                pages.currentName = name;
                if (into.focusBack) Qt.callLater(() => into.focusBack());
                else Qt.callLater(() => root.focusContent());
            }
        }
        SheetPage {
            id: mainPage
            width: parent.width
            implicitHeight: stack.implicitHeight
            // Each row is a plain container: the containers are the rows the sheet brings in one by one.
            Column {
                id: stack
                width: parent.width
                spacing: 10
                readonly property bool hasBrightness: Brightness.device !== ""
                readonly property bool hasBattery: Battery.available
                readonly property bool hasProfiles: Performance.available
                readonly property real tileWidth: (width - spacing) / 2
                Row {
                    spacing: stack.spacing
                    SwitchTile {
                        width: stack.tileWidth
                        keyScope: root.keyScope
                        tone: Theme.palette.toneConnectivity
                        symbol: Connectivity.wifiIcon; title: "Wi-Fi"; detail: Connectivity.wifiDetail
                        on: Connectivity.wifiEnabled; busy: Connectivity.wifiBusy; available: Connectivity.wifiUsable
                        onToggled: Connectivity.setWifi(!Connectivity.wifiEnabled)
                        onOpened: root.openPanel("network")
                    }
                    SwitchTile {
                        width: stack.tileWidth
                        keyScope: root.keyScope
                        tone: Theme.palette.toneConnectivity
                        symbol: Connectivity.bluetoothIcon; title: "Bluetooth"; detail: Connectivity.bluetoothDetail
                        on: Connectivity.bluetoothOn; busy: Connectivity.bluetoothBusy; available: !!Connectivity.adapter
                        fillIcon: true
                        onToggled: Connectivity.setBluetooth(!Connectivity.bluetoothOn)
                        onOpened: root.openPanel("bluetooth")
                    }
                }
                LevelRow {
                    width: stack.width; keyScope: root.keyScope
                    square.symbol: "local/speaker-hifi"
                    square.hint: Mixer.deviceName(Mixer.output)
                    square.onClicked: root.openPanel("output")
                    LevelSlider {
                        id: volume
                        anchors.fill: parent
                        keyScope: root.keyScope
                        readonly property var sink: Mixer.output
                        figureLeads: true
                        tone: Theme.palette.toneAudio
                        available: Mixer.available(sink)
                        level: Mixer.volume(sink); muted: Mixer.muted(sink); canMute: true; context: sink
                        symbolFor: value => Mixer.speakerIcon(value, volume.muted)
                        Accessible.name: "Volume · " + Mixer.reading(sink)
                        onMoved: (value, target) => Mixer.setVolume(target, Math.round(value))
                        onMuteToggled: Mixer.toggleMute(sink)
                    }
                }
                LevelRow {
                    width: stack.width; keyScope: root.keyScope
                    square.symbol: "local/microphone"
                    square.hint: Mixer.deviceName(Mixer.microphone)
                    square.onClicked: root.openPanel("input")
                    LevelSlider {
                        id: microphone
                        anchors.fill: parent
                        keyScope: root.keyScope
                        readonly property var source: Mixer.microphone
                        figureLeads: true
                        tone: Theme.palette.toneAudio
                        available: Mixer.available(source)
                        level: Mixer.volume(source); muted: Mixer.micMuted; canMute: true; context: source
                        symbolFor: value => microphone.muted ? "local/microphone-slash" : "local/microphone"
                        Accessible.name: "Microphone · " + (Mixer.micMuted ? "Muted" : Mixer.reading(source))
                        onMoved: (value, target) => Mixer.setVolume(target, Math.round(value))
                        onMuteToggled: Mixer.toggleMicMute()
                    }
                }
                // Without a backlight the row stays for night light's way into Display.
                LevelRow {
                    width: stack.width; keyScope: root.keyScope
                    visible: stack.hasBrightness || NightLight.available
                    square.symbol: "local/moon"
                    square.on: NightLight.on
                    square.tone: Theme.palette.toneBattery
                    square.hint: NightLight.available ? "Night light · " + (NightLight.on ? "on" : "off") : "Display"
                    square.onClicked: root.openPanel("display")
                    LevelSlider {
                        anchors.fill: parent
                        keyScope: root.keyScope
                        figureLeads: true
                        tone: Theme.palette.toneBattery
                        from: 1
                        available: Brightness.available
                        level: Brightness.percent; context: Brightness.device
                        symbolFor: value => value < 50 ? "local/sun-dim" : "local/sun"
                        Accessible.name: "Brightness · " + Brightness.value
                        onMoved: (value, target) => { if (target === Brightness.device) Brightness.setPercent(value); }
                    }
                }
                Rectangle {
                    visible: stack.hasBattery || stack.hasProfiles
                    width: parent.width; height: 1
                    color: Theme.fade(Theme.palette.text, .08)
                }
                // The battery in full and the profile by name, as two tall cards.
                Row {
                    visible: stack.hasBattery || stack.hasProfiles
                    spacing: stack.spacing
                    BatteryCard {
                        visible: stack.hasBattery
                        width: stack.width - (stack.hasProfiles ? 150 + stack.spacing : 0)
                        keyScope: root.keyScope
                        onChosen: root.openPanel("battery")
                    }
                    ProfileCard {
                        visible: stack.hasProfiles
                        width: stack.hasBattery ? 150 : stack.width
                        keyScope: root.keyScope
                    }
                }
            }
        }
        Repeater {
            id: slots
            model: 2
            delegate: SheetPage {
                id: slot
                // The panel this slot draws; it unloads once the slot has left.
                property string name: ""
                readonly property bool radio: name === "network" || name === "bluetooth"
                // Every panel ends the same way: a hairline, then its full tool where one exists:
                // its Settings page (Sound), or nmtui for Wi-Fi until Settings has a Network page.
                // Bluetooth, Display and Battery have none yet.
                readonly property var settings: ({
                    network: {label: "Wi-Fi settings…", command: [Launcher.terminal, "-e", "nmtui"]},
                    output: {label: "Sound settings…", page: "sound"},
                    input: {label: "Sound settings…", page: "sound"}
                })[name] || null
                function focusBack(): void { backButton.forceActiveFocus(); }
                // The panel's row for the sheet's opening: the page itself animates its own opacity.
                readonly property var rows: [column]
                onGone: name = ""
                width: pages.width
                implicitHeight: column.implicitHeight
                Column {
                    id: column
                    width: parent.width
                    spacing: 10
                    RowLayout {
                        width: parent.width; height: Theme.controlHeight; spacing: 6
                        ControlButton {
                            id: backButton
                            Layout.leftMargin: -6
                            Keys.forwardTo: [root.keyScope]
                            symbol: "local/arrow-left"
                            Accessible.name: "Back"
                            onClicked: root.back()
                        }
                        UiText {
                            Layout.fillWidth: true; Layout.minimumWidth: 0
                            text: ({network: "Wi-Fi", bluetooth: "Bluetooth", output: "Output", input: "Input", display: "Display", battery: "Battery"})[slot.name] || ""
                            role: "title"; color: Theme.palette.bright; elide: Text.ElideRight
                        }
                        RefreshButton {
                            visible: slot.radio
                            Layout.rightMargin: 4
                            keyScope: root.keyScope
                            enabled: slot.name === "network" ? Connectivity.wifiEnabled : Connectivity.bluetoothOn
                            busy: slot.name === "network" ? Connectivity.rescanning || Connectivity.scanning && !Connectivity.networks.length
                                : Connectivity.rediscovering
                            hint: slot.name === "network" ? "Look for networks" : "Look for devices"
                            onClicked: slot.name === "network" ? Connectivity.rescanWifi() : Connectivity.rediscoverBluetooth()
                        }
                        ToggleSwitch {
                            visible: slot.radio
                            Keys.forwardTo: [root.keyScope]
                            accent: Theme.palette.toneConnectivity
                            // Follows the radio, not the click.
                            checkable: false
                            checked: slot.name === "network" ? Connectivity.wifiEnabled : Connectivity.bluetoothOn
                            enabled: slot.name === "network" ? Connectivity.wifiUsable : !!Connectivity.adapter
                            Accessible.name: (slot.name === "network" ? "Wi-Fi" : "Bluetooth") + (checked ? " · on" : " · off")
                            onClicked: slot.name === "network" ? Connectivity.setWifi(!Connectivity.wifiEnabled) : Connectivity.setBluetooth(!Connectivity.bluetoothOn)
                        }
                    }
                    Loader {
                        width: parent.width
                        sourceComponent: ({network: wifiPanel, bluetooth: bluetoothPanel, output: outputPanel, input: inputPanel, display: displayPanel, battery: batteryPanel})[slot.name] || null
                    }
                    Column {
                        width: parent.width; spacing: 6
                        visible: !!slot.settings
                        Rectangle { width: parent.width; height: 1; color: Theme.fade(Theme.palette.text, .08) }
                        ActionRow {
                            width: parent.width; implicitHeight: Theme.controlHeight
                            Keys.forwardTo: [root.keyScope]
                            text: slot.settings ? slot.settings.label : ""
                            onClicked: {
                                const settings = slot.settings;
                                root.dismiss();
                                if (settings.page) Settings.open(settings.page); else Quickshell.execDetached(settings.command);
                            }
                        }
                    }
                }
            }
        }
        // The media sheet's page: the borrowed deck, the lyrics below it.
        SheetPage {
            id: mediaPage
            width: pages.width
            implicitHeight: deckSlot.height + (lyrics.shown ? Theme.sectionGap + lyrics.implicitHeight : 0)
            readonly property var rows: deck.rows.concat([lyricsRow])
            Binding { target: root; property: "lyricsShown"; value: lyrics.shown && root.page === "media" }
            Item {
                id: deckSlot
                width: parent.width
                height: deck.implicitHeight
                property Item home: null
                Component.onCompleted: { home = deck.parent; deck.parent = deckSlot; deck.width = Qt.binding(() => deckSlot.width); }
                Component.onDestruction: if (deck.parent === deckSlot) deck.parent = home;
            }
            Item {
                id: lyricsRow
                y: deckSlot.height + Theme.sectionGap
                width: parent.width; height: lyrics.implicitHeight
                LyricsView {
                    id: lyrics
                    anchors.fill: parent
                    player: deck.player
                    opacity: shown ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                }
            }
        }
        // The notification centre's page: its heading with Clear all, then the history.
        SheetPage {
            id: notificationsPage
            width: pages.width
            implicitHeight: notificationHeading.height + Theme.headerGap + notificationCenter.implicitHeight
            readonly property var rows: [notificationHeading, notificationCenter]
            RowLayout {
                id: notificationHeading
                width: parent.width; height: Theme.controlHeight; spacing: Theme.gap
                UiText { text: "Notifications"; role: "title"; color: Theme.palette.bright; Layout.fillWidth: true; Layout.minimumWidth: 0; elide: Text.ElideRight }
                ControlButton {
                    visible: Notifications.count > 0
                    Keys.forwardTo: [root.keyScope]
                    implicitHeight: 26; padding: 4
                    text: "Clear all"; textRole: "supporting"
                    accent: Theme.palette.toneNotifications
                    Accessible.name: "Clear all notifications"
                    onClicked: Notifications.clear("")
                }
            }
            NotificationCenter {
                id: notificationCenter
                y: notificationHeading.height + Theme.headerGap
                width: parent.width
                keyScope: root.keyScope
                onActivated: root.dismiss()
            }
        }
        Component { id: wifiPanel; WifiPanel { keyScope: root.keyScope; onLeave: root.dismiss() } }
        Component { id: bluetoothPanel; BluetoothPanel { keyScope: root.keyScope } }
        Component { id: outputPanel; OutputPanel { keyScope: root.keyScope } }
        Component { id: inputPanel; InputPanel { keyScope: root.keyScope } }
        Component { id: displayPanel; DisplayPanel { keyScope: root.keyScope } }
        Component { id: batteryPanel; BatteryPanel { keyScope: root.keyScope } }
    }
}
