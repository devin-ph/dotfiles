pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

// The control centre's Bluetooth panel: paired devices and those nearby (discovered while it
// shows); a click pairs, connects or disconnects (BluetoothPairing). A connected device shows its
// battery, and offers to disconnect when touched. Its switch is in the panel's header; renaming,
// removing and connecting automatically are on Settings' Bluetooth page.
Column {
    id: root
    property Item keyScope: null
    readonly property color sheetTone: Theme.palette.toneConnectivity
    readonly property var forward: keyScope ? [keyScope] : []
    spacing: Theme.gap
    Component.onCompleted: Connectivity.discoveryWatchers++
    Component.onDestruction: Connectivity.discoveryWatchers--
    BluetoothPairing { id: pairing }
    ScrollView {
        id: devicesScroll
        width: parent.width; height: Math.min(220, deviceList.implicitHeight); clip: true; contentWidth: availableWidth
        visible: Connectivity.bluetoothOn && Connectivity.bluetoothListed.length > 0
        ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
        Column {
            id: deviceList
            width: devicesScroll.availableWidth; spacing: 2
            Repeater {
                model: Connectivity.bluetoothListed
                delegate: ActionRow {
                    required property var modelData
                    width: parent.width; implicitHeight: 40
                    Keys.forwardTo: root.forward
                    text: Connectivity.bluetoothName(modelData); symbol: Connectivity.bluetoothSymbol(modelData)
                    selected: modelData.connected
                    // The device in use sits on the faint selection fill.
                    ink: selected ? Theme.palette.bright : Theme.palette.text
                    accent: selected ? Theme.palette.selectionFill : Theme.toneFor(root)
                    detail: modelData.pairing ? "Pairing… · cancel" : Connectivity.bluetoothActivity(modelData)
                        || (modelData.connected ? (hovered || visualFocus ? "Disconnect" : Connectivity.bluetoothBattery(modelData))
                        : modelData.blocked ? "Blocked" : modelData.paired ? "Paired" : "Pair")
                    enabled: !modelData.blocked && !Connectivity.bluetoothSwitching(modelData)
                    opacity: enabled ? 1 : Theme.disabledOpacity
                    onClicked: pairing.choose(modelData)
                }
            }
        }
    }
    UiText {
        width: parent.width; role: "supporting"; wrapMode: Text.Wrap
        text: !Connectivity.adapter ? "No Bluetooth adapter. Check bluetooth.service; if it started after the shell, restart the shell." : !Connectivity.bluetoothOn || Connectivity.bluetoothListed.length ? ""
            : Connectivity.discovering ? "Looking for nearby devices…" : "No devices found nearby."
        visible: text.length > 0
    }
    UiText { width: parent.width; text: pairing.error; visible: text.length > 0; color: Theme.palette.warning; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight }
}
