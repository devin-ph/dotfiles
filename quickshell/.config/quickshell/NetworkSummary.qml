import QtQuick
import QtQuick.Layouts

// The network in use at a glance, on the Network page's row for it and at the head of its own
// page: its signal (or the cable) in a disc of the tone, its name, its speed down and up (or No
// internet), and Sign in behind a captive portal; what follows at its end goes in (a ›,
// Disconnect). `primary`: the connection the speed and a portal are about is this one.
RowLayout {
    id: root
    property bool wifi: true
    property real strength: 0
    property string name: ""
    property bool primary: true
    property int disc: 34
    default property alias trailing: tail.data
    readonly property color tone: Theme.palette.toneConnectivity
    spacing: 12
    Rectangle {
        Layout.preferredWidth: root.disc; Layout.preferredHeight: root.disc; radius: root.disc / 2
        color: Theme.fade(root.tone, .2)
        WifiSignal { visible: root.wifi; anchors.centerIn: parent; width: root.disc / 2; height: width; strength: root.strength; ink: root.tone }
        SymbolIcon { visible: !root.wifi; anchors.centerIn: parent; width: root.disc / 2; height: width; name: "devices/network-wired"; ink: root.tone }
    }
    ColumnLayout {
        Layout.fillWidth: true; Layout.minimumWidth: 0
        spacing: 2
        UiText { Layout.fillWidth: true; text: root.name; role: "label"; strong: true; color: Theme.palette.bright; elide: Text.ElideRight }
        Row {
            Layout.alignment: Qt.AlignLeft
            visible: root.primary && (Connectivity.measured || Connectivity.limited)
            spacing: 10
            UiText { visible: Connectivity.measured; text: "↓ " + Metrics.rate(Connectivity.download); role: "supporting"; numeric: true }
            UiText { visible: Connectivity.measured; text: "↑ " + Metrics.rate(Connectivity.upload); role: "supporting"; numeric: true }
            UiText { visible: Connectivity.limited; text: "No internet"; role: "supporting"; color: Theme.palette.warning }
        }
    }
    ControlButton {
        visible: root.primary && Connectivity.portal
        implicitHeight: 30; padding: 4; implicitWidth: 72
        text: "Sign in"; textRole: "label"; emphasized: true
        ink: Theme.palette.warning; accent: Theme.palette.warning
        Accessible.name: "Sign in to " + root.name
        onClicked: Connectivity.signIn()
    }
    Row { id: tail; spacing: 8; Layout.alignment: Qt.AlignVCenter }
}
