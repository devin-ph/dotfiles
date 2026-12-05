import QtQuick

// One network's row in the Wi-Fi panel: its name and state, and Sign in behind a captive portal.
Item {
    id: root
    property Item keyScope: null
    property string name: ""
    property string symbol: ""
    property string detail: ""
    // The network in use, or the one a form is open for.
    property bool current: false
    property bool portal: false
    property bool busy: false
    property string accessibleName: ""
    // A click does something here (connects, or shows details): the pointer tints the row.
    property bool clickable: false
    // A click opens the network's page in Settings (the network in use): a › slides in.
    property bool leads: false
    signal activated()
    signal signIn()
    readonly property bool hovered: row.hovered || row.visualFocus
    readonly property bool offering: hovered && clickable && !busy
    readonly property color tone: Theme.palette.toneConnectivity
    readonly property var forward: keyScope ? [keyScope] : []
    width: parent ? parent.width : 0
    implicitHeight: 40
    Item {
        anchors.fill: parent
        // The pointer on a row tints it in the tone, so it reads as something to click.
        Rectangle {
            anchors.fill: parent
            radius: Theme.controlRadius
            color: Theme.fade(root.tone, .16)
            opacity: root.offering && !root.current ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
        }
        ActionRow {
            id: row
            anchors.fill: parent
            Keys.forwardTo: root.forward
            text: root.name
            symbol: root.symbol
            selected: root.current
            // The network in use sits on the faint selection fill, in the tone while the pointer is on it.
            ink: root.current || root.offering ? Theme.palette.bright : Theme.palette.text
            accent: root.current && !root.offering ? Theme.palette.selectionFill : root.tone
            enabled: !root.busy
            detail: root.detail
            Accessible.name: root.accessibleName || text + (detail ? " · " + detail : "")
            rightPadding: padding + (signInButton.visible ? signInButton.width + 8 : 0) + (root.leads ? 18 : 0)
            opacity: enabled ? 1 : Theme.disabledOpacity
            onClicked: root.activated()
        }
        SymbolIcon {
            visible: root.leads
            anchors.right: parent.right; anchors.verticalCenter: parent.verticalCenter
            anchors.rightMargin: root.offering ? 10 : 16
            Behavior on anchors.rightMargin { NumberAnimation { duration: Theme.motionPopup; easing.type: Easing.OutCubic } }
            width: 14; height: 14
            name: "local/caret-right"
            ink: root.tone
            opacity: root.offering ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
        }
        ControlButton {
            id: signInButton
            visible: root.portal
            anchors.right: parent.right; anchors.rightMargin: 4; anchors.verticalCenter: parent.verticalCenter
            implicitHeight: 30; padding: 4; implicitWidth: 72
            Keys.forwardTo: root.forward
            text: "Sign in"; textRole: "label"; emphasized: true
            ink: Theme.palette.warning; accent: Theme.palette.warning
            Accessible.name: "Sign in to " + root.name
            onClicked: root.signIn()
        }
    }
}
