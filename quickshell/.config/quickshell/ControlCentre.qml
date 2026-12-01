pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell

// The control centre: the quick controls on one sheet, opened from the bar's cluster of audio,
// network and battery. Its main page is a grid of modules: the Wi-Fi and Bluetooth tiles, volume
// and brightness as tall levels, the battery and the performance profile. A tile's name, the
// battery card, the volume's device (or holding the volume) open that module's panel, pushed in
// sideways on the same glass, which springs to the panel's height. Every panel has one anatomy:
// ← and its name (with its radio's switch), its content, then its full tool where one exists.
PopupSheet {
    id: root
    headed: false
    title: "Control centre"
    // The page on show: "" for the main page, or a panel: network, bluetooth, output, input, battery.
    property string page: ""
    // Asked for while the sheet is still closing, it reopens on that panel, not the main page.
    property string reopening: ""
    function openPanel(name: string): void {
        page = name;
        if (shown) return;
        reopening = name; present(); reopening = "";
    }
    // A panel's ←, Escape and the bar's cluster lead back to the main page.
    function back(): void { page = ""; }
    canGoBack: page !== ""
    onBackRequested: back()
    onVisibleChanged: if (!visible) page = reopening
    onOpened: { Performance.refresh(); Brightness.refresh(); Mixer.readPorts(); }
    sheetBody: Item {
        id: pages
        // The page on show: a panel arrives from the right, the main page from the left.
        property Item current: mainPage
        readonly property real target: current ? current.implicitHeight : 0
        // The glass springs to the new height; the window keeps the larger one meanwhile.
        Spring { id: glass; epsilon: .1 }
        property real from: 0
        implicitHeight: glass.value
        readonly property real reserveHeight: glass.running ? Math.ceil(Math.max(target, from) * 1.01) : target
        onTargetChanged: { from = glass.value; if (ready) glass.to(target, Theme.springs.height); else glass.jump(target); }
        property bool ready: false
        Component.onCompleted: {
            if (root.page) { const slot = slots.itemAt(0); slot.name = root.page; slot.show(); current = slot; }
            else mainPage.show();
            glass.jump(target);
            ready = true;
        }
        // The rows the sheet brings in one by one as it opens.
        readonly property var rows: current === mainPage ? Array.from(grid.children) : [current.body]
        // The two panel slots take turns, so one panel can replace another (the IPC's open()).
        Connections {
            target: root
            function onPageChanged(): void {
                if (!pages.ready) return;
                const out = pages.current, name = root.page;
                if (out !== mainPage && out.name === name) return;
                const direction = name ? 1 : -1;
                let into = mainPage;
                if (name) {
                    into = slots.itemAt(out === slots.itemAt(0) ? 1 : 0);
                    into.name = name;
                }
                out.leave(direction);
                into.arrive(direction);
                pages.current = into;
                if (into === mainPage) Qt.callLater(() => root.focusContent());
                else Qt.callLater(() => into.focusBack());
            }
        }
        SheetPage {
            id: mainPage
            width: parent.width
            implicitHeight: grid.implicitHeight
        Item {
                id: grid
                width: parent.width
                readonly property int rowHeight: 82
                readonly property int spacing: 10
                readonly property real columnWidth: (width - spacing * 3) / 4
                readonly property bool hasBrightness: Brightness.available
                readonly property bool hasBattery: Battery.available
                readonly property bool hasProfiles: Performance.available
                // A desktop with neither a battery nor profiles has no third row.
                implicitHeight: hasBattery || hasProfiles ? rowHeight * 3 + spacing * 2 : rowHeight * 2 + spacing
                // Each module sits in a plain cell: the cells are the rows the sheet brings in one by one.
                component Cell: Item {
                    property int row: 0
                    property int column: 0
                    property int rowSpan: 1
                    property int columnSpan: 1
                    x: column * (grid.columnWidth + grid.spacing)
                    y: row * (grid.rowHeight + grid.spacing)
                    width: columnSpan * grid.columnWidth + (columnSpan - 1) * grid.spacing
                    height: rowSpan * grid.rowHeight + (rowSpan - 1) * grid.spacing
                }
                Cell {
                    row: 0; column: 0; columnSpan: 2
                    SwitchTile {
                        anchors.fill: parent
                        keyScope: root.keyScope
                        tone: Theme.palette.toneConnectivity
                        symbol: Connectivity.wifiIcon; title: "Wi-Fi"; detail: Connectivity.wifiDetail
                        on: Connectivity.wifiEnabled; busy: Connectivity.wifiBusy; available: Connectivity.wifiUsable
                        onToggled: Connectivity.setWifi(!Connectivity.wifiEnabled)
                        onOpened: root.openPanel("network")
                    }
                }
                Cell {
                    row: 0; column: 2; rowSpan: 2; columnSpan: grid.hasBrightness ? 1 : 2
                    LevelSlider {
                        id: volume
                        anchors.fill: parent
                        keyScope: root.keyScope
                        readonly property var sink: Mixer.defaultSink
                        vertical: true
                        tone: Theme.palette.toneAudio
                        available: Mixer.available(sink)
                        level: Mixer.volume(sink); muted: Mixer.muted(sink); canMute: true; context: sink
                        symbolFor: value => volume.muted ? "local/speaker-slash" : value <= 0 ? "local/speaker-none" : value < 50 ? "local/speaker-low" : "local/speaker-high"
                        Accessible.name: "Volume · " + Mixer.reading(sink)
                        onMoved: (value, target) => Mixer.setVolume(target, Math.round(value))
                        onMuteToggled: Mixer.toggleMute(sink)
                        canHold: true
                        onHeld: root.openPanel("output")
                    }
                    // The device that plays the sound, in the corner: touching it opens Output, where the
                    // outputs and the microphone are chosen.
                    Item {
                        id: device
                        x: parent.width - 34; y: 6; width: 28; height: 28
                        readonly property bool onFill: volume.position > .8
                        readonly property color ink: !onFill ? Theme.palette.muted : volume.muted ? Theme.palette.text : Theme.palette.onAccent
                        activeFocusOnTab: true
                        Keys.forwardTo: [root.keyScope]
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter) { root.openPanel("output"); event.accepted = true; }
                        }
                        Accessible.role: Accessible.Button
                        Accessible.name: "Output · " + Mixer.deviceName(volume.sink)
                        Accessible.onPressAction: root.openPanel("output")
                        Rectangle {
                            anchors.fill: parent; radius: 8
                            color: Theme.fade(device.onFill && !volume.muted ? Theme.palette.onAccent : Theme.palette.text, devicePointer.containsMouse ? (device.onFill && !volume.muted ? .10 : Theme.hoverAlpha) : 0)
                            border.width: device.activeFocus ? Theme.focusWidth : 0
                            border.color: Theme.palette.focus
                            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
                        }
                        SymbolIcon {
                            anchors.centerIn: parent; width: 16; height: 16
                            name: Mixer.deviceIcon(volume.sink); ink: device.ink
                        }
                        MouseArea {
                            id: devicePointer
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.openPanel("output")
                        }
                        Hint { owner: device; requested: devicePointer.containsMouse; text: Mixer.deviceName(volume.sink) }
                    }
                }
                Cell {
                    visible: grid.hasBrightness
                    row: 0; column: 3; rowSpan: 2
                    LevelSlider {
                        id: brightness
                        anchors.fill: parent
                        keyScope: root.keyScope
                        vertical: true
                        tone: Theme.palette.toneBattery
                        from: 1
                        available: Brightness.available
                        level: Brightness.percent; context: Brightness.device
                        symbolFor: value => value < 50 ? "local/sun-dim" : "local/sun"
                        Accessible.name: "Brightness · " + Brightness.value
                        onMoved: (value, target) => { if (target === Brightness.device) Brightness.setPercent(value); }
                    }
                }
                Cell {
                    row: 1; column: 0; columnSpan: 2
                    SwitchTile {
                        anchors.fill: parent
                        keyScope: root.keyScope
                        tone: Theme.palette.toneConnectivity
                        symbol: Connectivity.bluetoothIcon; title: "Bluetooth"; detail: Connectivity.bluetoothDetail
                        on: Connectivity.bluetoothOn; busy: Connectivity.bluetoothBusy; available: !!Connectivity.adapter
                        fillIcon: true
                        onToggled: Connectivity.setBluetooth(!Connectivity.bluetoothOn)
                        onOpened: root.openPanel("bluetooth")
                    }
                }
                Cell {
                    visible: grid.hasBattery
                    row: 2; column: 0; columnSpan: grid.hasProfiles ? 2 : 4
                    BatteryCard {
                        anchors.fill: parent
                        keyScope: root.keyScope
                        onChosen: root.openPanel("battery")
                    }
                }
                Cell {
                    visible: grid.hasProfiles
                    row: 2; column: grid.hasBattery ? 2 : 0; columnSpan: grid.hasBattery ? 2 : 4
                    ProfileCard {
                        anchors.fill: parent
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
                // Every panel ends the same way: a hairline, then its full tool where one exists
                // (Settings pages replace them in S16; Bluetooth and Battery have none yet).
                readonly property var settings: ({
                    network: {label: "Wi-Fi settings…", command: [Launcher.terminal, "-e", "nmtui"]},
                    output: {label: "Device settings…", command: ["pavucontrol"]},
                    input: {label: "Device settings…", command: ["pavucontrol"]}
                })[name] || null
                function focusBack(): void { backButton.forceActiveFocus(); }
                // The panel's row for the sheet's opening: the page itself animates its own opacity.
                readonly property Item body: column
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
                            text: ({network: "Wi-Fi", bluetooth: "Bluetooth", output: "Output", input: "Input", battery: "Battery"})[slot.name] || ""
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
                        sourceComponent: ({network: wifiPanel, bluetooth: bluetoothPanel, output: outputPanel, input: inputPanel, battery: batteryPanel})[slot.name] || null
                    }
                    Column {
                        width: parent.width; spacing: 6
                        visible: !!slot.settings
                        Rectangle { width: parent.width; height: 1; color: Theme.fade(Theme.palette.text, .08) }
                        ActionRow {
                            width: parent.width; implicitHeight: Theme.controlHeight
                            Keys.forwardTo: [root.keyScope]
                            text: slot.settings ? slot.settings.label : ""
                            onClicked: { const command = slot.settings.command; root.dismiss(); Quickshell.execDetached(command); }
                        }
                    }
                }
            }
        }
        Component { id: wifiPanel; WifiPanel { keyScope: root.keyScope; onLeave: root.dismiss() } }
        Component { id: bluetoothPanel; BluetoothPanel { keyScope: root.keyScope } }
        Component { id: outputPanel; OutputPanel { keyScope: root.keyScope } }
        Component { id: inputPanel; InputPanel { keyScope: root.keyScope } }
        Component { id: batteryPanel; BatteryPanel { keyScope: root.keyScope } }
    }
}
