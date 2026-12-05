pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// The page of a paired device (Settings › Bluetooth › its name), in cards:
// - its head: its icon (in the tone while connected), name and state with its battery, and
//   Connect or Disconnect (through the page's BluetoothPairing, which says why one failed);
// - its name, edited in a dialog (BluetoothNameDialog), and whether it connects automatically
//   (BlueZ's Trusted: off, the device cannot connect by itself, only when asked from here or the
//   panel);
// - its address;
// - Remove this device, asked twice.
Column {
    id: root
    required property string address
    property Item keyScope: null
    property BluetoothPairing pairing: null
    readonly property var device: Connectivity.bluetoothDevices.find(d => d.address === address && d.paired) || null
    readonly property bool connected: !!device && device.connected
    readonly property color tone: Theme.palette.toneConnectivity
    // Remove asked once: its button shows. Removing that did not happen says so.
    property bool removeAsked: false
    property string removeError: ""
    function remove(): void {
        removeAsked = false; removeError = "";
        if (!device) return;
        device.forget();
        removeCheck.restart();
    }
    Timer { id: removeCheck; interval: 5000; onTriggered: if (root.device) root.removeError = "The device could not be removed. Try again." }

    width: parent ? parent.width : 0
    spacing: 22
    // A click on the page's empty space takes Remove back.
    TapHandler { onTapped: { root.removeAsked = false; if (root.keyScope) root.keyScope.forceActiveFocus(); } }

    // The head.
    SettingsCard {
        error: root.pairing && root.device && root.pairing.failed === root.device ? root.pairing.error : ""
        RowLayout {
            x: 12; width: parent.width - 24; height: 64
            spacing: 12
            Rectangle {
                Layout.preferredWidth: 40; Layout.preferredHeight: 40; radius: 20
                color: root.connected ? Theme.fade(root.tone, .2) : Theme.fade(Theme.palette.text, .08)
                Behavior on color { ColorAnimation { duration: Theme.motionFast } }
                SymbolIcon {
                    anchors.centerIn: parent; width: 20; height: 20
                    name: Connectivity.bluetoothSymbol(root.device)
                    ink: root.connected ? root.tone : Theme.palette.muted
                }
            }
            ColumnLayout {
                Layout.fillWidth: true; Layout.minimumWidth: 0
                spacing: 2
                UiText { Layout.fillWidth: true; text: Connectivity.bluetoothName(root.device); role: "label"; strong: true; color: Theme.palette.bright; elide: Text.ElideRight }
                UiText { Layout.fillWidth: true; text: Connectivity.bluetoothStatus(root.device); role: "supporting"; elide: Text.ElideRight }
            }
            TonalButton {
                label: root.connected ? "Disconnect" : "Connect"
                tone: root.tone
                enabled: Connectivity.bluetoothOn && !!root.device && !Connectivity.bluetoothSwitching(root.device)
                opacity: enabled ? 1 : Theme.disabledOpacity
                Accessible.name: label + " " + Connectivity.bluetoothName(root.device)
                onClicked: root.pairing.setConnected(root.device, !root.connected)
            }
        }
    }

    SettingsCard {
        SettingsRow {
            id: nameRow
            divider: false; rowHeight: 48
            title: "Name"; titleColor: Theme.palette.bright
            TonalButton {
                anchors.verticalCenter: parent.verticalCenter
                label: "Edit"; tone: Theme.palette.text
                Accessible.name: "Edit name"
                onClicked: nameDialog.begin()
            }
        }
        SettingsRow {
            rowHeight: 48
            title: "Connect automatically"; titleColor: Theme.palette.bright
            ToggleSwitch {
                anchors.verticalCenter: parent.verticalCenter
                accent: root.tone
                checkable: false
                checked: !!root.device && root.device.trusted
                Accessible.name: "Connect automatically" + (checked ? " · on" : " · off")
                onClicked: if (root.device) root.device.trusted = !root.device.trusted
            }
        }
    }
    // Over the whole window, not the page.
    BluetoothNameDialog {
        id: nameDialog
        parent: root.keyScope
        device: root.device
        onSaved: nameRow.confirm()
        onClosed: if (root.keyScope) root.keyScope.forceActiveFocus()
    }

    SettingsCard {
        SettingsRow {
            id: addressRow
            divider: false
            rowHeight: 38
            title: "Address"
            titleColor: Theme.palette.muted
            UiText { width: Math.min(implicitWidth, addressRow.width * .66); horizontalAlignment: Text.AlignRight; text: root.address; numeric: true; elide: Text.ElideMiddle }
        }
    }

    SettingsCard {
        error: root.removeError
        SettingsRow {
            divider: false
            title: "Remove this device"; titleColor: Theme.palette.critical
            clickable: true
            selected: root.removeAsked
            onClicked: root.removeAsked = !root.removeAsked
            TonalButton {
                visible: root.removeAsked
                label: "Remove"
                tone: Theme.palette.critical
                Accessible.name: "Remove " + Connectivity.bluetoothName(root.device)
                onClicked: root.remove()
            }
        }
    }
}
