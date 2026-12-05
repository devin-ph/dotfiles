pragma ComponentBehavior: Bound
import QtQuick

// Settings' Bluetooth page, in cards:
// - Bluetooth: its switch.
// - My devices: the paired ones, connected first, each with its state (and battery); a click opens
//   the device's page.
// - Nearby devices (↻ beside the title), discovered while the page is on screen: a click pairs,
//   then connects (BluetoothPairing); a click while it pairs cancels; a failure says so beneath.
// A paired device has a page of its own (BluetoothDetails), pushed in from the right; Settings
// shows `crumb` in its title and calls back() for its ‹ and Escape. The control centre's
// Bluetooth panel keeps the quick part (connect, disconnect, pair).
Item {
    id: root
    property Item keyScope: null
    readonly property color sheetTone: Theme.palette.toneConnectivity

    // The device whose page is open, by its address ("" on the main page); `builtAddress` keeps its
    // page built while it slides out.
    property string openAddress: ""
    property string builtAddress: ""
    readonly property var openDevice: openAddress ? paired.find(d => d.address === openAddress) || null : null
    readonly property string crumb: openDevice ? Connectivity.bluetoothName(openDevice) : ""
    function open(device: var): void {
        if (!device || !device.paired || device.address === openAddress) return;
        mainPage.leave(1); detailsPage.arrive(1);
        builtAddress = device.address; openAddress = device.address;
    }
    function back(): bool {
        if (!openAddress) return false;
        detailsPage.leave(-1); mainPage.arrive(-1);
        openAddress = "";
        return true;
    }
    // Its page closes once the device is removed (or the adapter goes away).
    readonly property bool openGone: openAddress.length > 0 && !openDevice
    onOpenGoneChanged: if (openGone) back()

    // It discovers while its list of nearby devices is on screen (Settings' window on a workspace
    // shown, the main page): a device connects more reliably without it.
    readonly property bool discovers: Settings.onScreen && !openAddress
    property bool discoveryHeld: false
    function holdDiscovery(on: bool): void {
        if (on === discoveryHeld) return;
        discoveryHeld = on;
        Connectivity.discoveryWatchers += on ? 1 : -1;
    }
    onDiscoversChanged: holdDiscovery(discovers)
    Component.onCompleted: { holdDiscovery(discovers); mainPage.show(); }
    Component.onDestruction: holdDiscovery(false)

    readonly property BluetoothPairing pairing: BluetoothPairing {}
    readonly property var paired: Connectivity.bluetoothDevices.filter(d => d.paired)
    readonly property var nearby: Connectivity.bluetoothOn ? Connectivity.bluetoothListed.filter(d => !d.paired) : []

    width: parent ? parent.width : 0
    implicitHeight: openAddress ? detailsPage.height : mainPage.height

    SheetPage {
        id: mainPage
        width: parent.width; height: mainColumn.implicitHeight
        Column {
            id: mainColumn
            width: parent.width
            spacing: 22

            SettingsCard {
                SettingsRow {
                    divider: false
                    title: "Bluetooth"; titleColor: Theme.palette.bright
                    subtitle: Connectivity.adapter ? "" : "No Bluetooth adapter"
                    ToggleSwitch {
                        accent: root.sheetTone
                        checkable: false
                        checked: Connectivity.bluetoothOn
                        enabled: !!Connectivity.adapter
                        Accessible.name: "Bluetooth" + (checked ? " · on" : " · off")
                        onClicked: Connectivity.setBluetooth(!Connectivity.bluetoothOn)
                    }
                }
            }

            SettingsCard {
                title: "My devices"
                visible: root.paired.length > 0
                Repeater {
                    model: root.paired
                    delegate: Column {
                        id: entry
                        required property var modelData
                        required property int index
                        width: parent.width
                        SettingsRow {
                            divider: entry.index > 0
                            rowHeight: 52
                            symbol: Connectivity.bluetoothSymbol(entry.modelData)
                            ink: entry.modelData.connected ? root.sheetTone : Theme.palette.text
                            title: Connectivity.bluetoothName(entry.modelData)
                            titleColor: entry.modelData.connected ? Theme.palette.bright : Theme.palette.text
                            subtitle: Connectivity.bluetoothStatus(entry.modelData)
                            busy: Connectivity.bluetoothSwitching(entry.modelData)
                            clickable: true
                            chevron: true
                            onClicked: root.open(entry.modelData)
                        }
                        // Why connecting it failed, here after pairing it or from its page.
                        UiText {
                            x: 44; width: parent.width - 44 - 14; bottomPadding: 10
                            visible: root.pairing.failed === entry.modelData && root.pairing.error.length > 0
                            text: root.pairing.error; color: Theme.palette.warning; wrapMode: Text.Wrap
                        }
                    }
                }
            }

            SettingsCard {
                title: "Nearby devices"
                visible: Connectivity.bluetoothOn
                trailing: Component {
                    RefreshButton {
                        keyScope: root.keyScope
                        busy: Connectivity.rediscovering
                        hint: "Look for devices"
                        onClicked: Connectivity.rediscoverBluetooth()
                    }
                }
                // Nothing nearby (yet): the card still holds ↻, and says so.
                SettingsRow {
                    visible: root.nearby.length === 0
                    divider: false
                    title: Connectivity.discovering ? "Looking for devices…" : "No devices found"
                    titleColor: Theme.palette.muted
                }
                Repeater {
                    model: root.nearby
                    delegate: Column {
                        id: entry
                        required property var modelData
                        required property int index
                        width: parent.width
                        SettingsRow {
                            divider: entry.index > 0
                            symbol: Connectivity.bluetoothSymbol(entry.modelData)
                            title: Connectivity.bluetoothName(entry.modelData)
                            faded: entry.modelData.blocked
                            clickable: !entry.modelData.blocked
                            busy: root.pairing.busyWith(entry.modelData) || entry.modelData.pairing
                            onClicked: root.pairing.choose(entry.modelData)
                        }
                        UiText {
                            x: 44; width: parent.width - 44 - 14; bottomPadding: 10
                            visible: root.pairing.failed === entry.modelData && root.pairing.error.length > 0
                            text: root.pairing.error; color: Theme.palette.warning; wrapMode: Text.Wrap
                        }
                    }
                }
            }
        }
    }

    SheetPage {
        id: detailsPage
        width: parent.width; height: details.item ? details.item.implicitHeight : 0
        onGone: if (!root.openAddress) root.builtAddress = ""
        Loader {
            id: details
            width: parent.width
            active: root.builtAddress.length > 0
            sourceComponent: BluetoothDetails { address: root.builtAddress; keyScope: root.keyScope; pairing: root.pairing }
        }
    }
}
