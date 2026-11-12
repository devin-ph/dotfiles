pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// The control centre (ticket 13; SwayNC's panel before): the notifications view of the controls
// popup. Do not disturb, then one notification stack per app (newest first). A collapsed stack is
// its newest card with up to two edges behind it; a click expands it into a frame with a header
// (clear), and a click anywhere but its cards collapses it. Only one stack is expanded at a time. Clear all lives in the sheet's heading
// (ControlsPopup). Built afresh each time the sheet opens, so every stack starts collapsed.
Column {
    id: view
    // The sheet that routes Escape and Tab; controls forward their keys to it.
    property Item keyScope: null
    readonly property var forward: keyScope ? [keyScope] : []
    readonly property int maxListHeight: 520
    // The key of the one expanded stack, or "".
    property string expanded: ""
    // A card was clicked to activate its notification: the sheet closes.
    signal activated()
    spacing: 12
    // Do not disturb as a switch.
    Card {
        width: parent.width
        padding: 10
        symbol: Notifications.dnd ? "status/notifications-disabled" : "legacy/preferences-system-notifications"
        title: "Do not disturb"
        subtitle: Notifications.dnd ? "Only critical popups show" : ""
        tone: Notifications.dnd ? Theme.toneFor(view) : Theme.palette.text; filled: Notifications.dnd
        trailing: Component {
            ToggleSwitch {
                Keys.forwardTo: view.forward
                checked: Notifications.dnd
                Accessible.name: "Do not disturb · " + (Notifications.dnd ? "on" : "off")
                onClicked: Notifications.setDnd(!Notifications.dnd)
            }
        }
    }
    // Empty: a calm bell and a line of reassurance.
    Column {
        width: parent.width
        visible: Notifications.count === 0
        topPadding: 18; bottomPadding: 18; spacing: 8
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 56; height: 56; radius: 28
            color: Theme.fade(Theme.toneFor(view), .10)
            SymbolIcon { anchors.centerIn: parent; width: 24; height: 24; name: "legacy/preferences-system-notifications"; ink: Theme.toneFor(view) }
        }
        UiText { anchors.horizontalCenter: parent.horizontalCenter; text: "All caught up"; role: "label"; strong: true; color: Theme.palette.bright }
        UiText { anchors.horizontalCenter: parent.horizontalCenter; text: "New notifications will appear here"; role: "supporting" }
    }
    Flickable {
        id: scroller
        width: parent.width
        visible: Notifications.count > 0
        height: Math.min(groups.implicitHeight, view.maxListHeight)
        contentHeight: groups.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        // A click between the stacks collapses the expanded one.
        MouseArea {
            width: scroller.width; height: groups.implicitHeight
            onClicked: view.expanded = ""
        }
        Column {
            id: groups
            width: scroller.width
            spacing: 10
            Repeater {
                model: Notifications.groups
                delegate: Item {
                    id: group
                    required property var modelData
                    readonly property var items: modelData.notifications
                    readonly property bool stacked: items.length > 1
                    readonly property bool open: view.expanded === modelData.key && stacked
                    readonly property int edges: Math.min(2, items.length - 1)
                    width: groups.width
                    // Expanding and collapsing resize the stack while one state fades into the other.
                    height: open ? frame.height : collapsed.height
                    clip: true
                    Behavior on height { NumberAnimation { duration: Theme.motionResize; easing.type: Easing.OutCubic } }
                    // Expanded: one frame holds the app's header and its cards. A click on a card
                    // acts on it as usual; anywhere else in the frame collapses the stack.
                    Rectangle {
                        id: frame
                        opacity: group.open ? 1 : 0
                        visible: opacity > 0
                        enabled: group.open
                        Behavior on opacity { NumberAnimation { duration: Theme.motionResize; easing.type: Easing.OutCubic } }
                        width: parent.width
                        height: frameBody.implicitHeight + 12
                        radius: Theme.controlRadius + 5
                        // Never lit itself: only the cards inside it show hover.
                        color: Theme.fade(Theme.palette.text, .04)
                        border.color: Theme.fade(Theme.palette.text, .08)
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: view.expanded = ""
                        }
                        Column {
                            id: frameBody
                            x: 6; y: 6
                            width: parent.width - 12
                            spacing: 6
                            RowLayout {
                                width: parent.width; height: 26
                                spacing: Theme.gap
                                Image {
                                    readonly property string icon: Notifications.appIconFor(group.items[0])
                                    visible: icon.length > 0
                                    Layout.leftMargin: 6
                                    Layout.preferredWidth: 16; Layout.preferredHeight: 16
                                    sourceSize.width: 32; sourceSize.height: 32
                                    source: icon; asynchronous: true
                                }
                                UiText {
                                    Layout.fillWidth: true; Layout.minimumWidth: 0
                                    text: group.modelData.name + " · " + group.items.length
                                    role: "overline"; elide: Text.ElideRight
                                }
                                ControlButton {
                                    Keys.forwardTo: view.forward
                                    implicitHeight: 24; padding: 2
                                    text: "Clear"; textRole: "supporting"
                                    accent: Theme.toneFor(view)
                                    Accessible.name: "Clear " + group.modelData.name
                                    onClicked: Notifications.clear(group.modelData.key)
                                }
                            }
                            Repeater {
                                // Kept while collapsed so the frame can fade out whole.
                                model: group.stacked ? group.items : []
                                delegate: NotificationCard {
                                    required property var modelData
                                    width: frameBody.width
                                    notification: modelData
                                    popup: false
                                    showApp: false
                                    keyScope: view.keyScope
                                    onActivated: view.activated()
                                }
                            }
                        }
                    }
                    // Collapsed: the newest card, with the edges of the ones under it.
                    Item {
                        id: collapsed
                        opacity: group.open ? 0 : 1
                        visible: opacity > 0
                        enabled: !group.open
                        Behavior on opacity { NumberAnimation { duration: Theme.motionResize; easing.type: Easing.OutCubic } }
                        width: parent.width
                        height: top.height + group.edges * 6
                        Repeater {
                            model: group.edges
                            // Each edge shows only below the one above it (the cards are translucent).
                            delegate: Item {
                                id: edge
                                required property int index
                                y: top.height + index * 6
                                width: group.width; height: 6
                                clip: true
                                Rectangle {
                                    x: 8 * (edge.index + 1); y: 6 - 2 * Theme.controlRadius
                                    width: edge.width - 2 * x; height: 2 * Theme.controlRadius
                                    radius: Theme.controlRadius
                                    // The edges light up with the card on top of them.
                                    color: top.hovered ? Qt.tint(Theme.palette.card, Theme.fade(Theme.palette.text, Theme.hoverAlpha)) : Theme.palette.card
                                    opacity: edge.index === 0 ? .9 : .6
                                    border.color: Theme.fade(Theme.palette.text, top.hovered ? .12 : .08)
                                    Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
                                }
                            }
                        }
                        NotificationCard {
                            id: top
                            width: parent.width
                            notification: group.items[0]
                            popup: false
                            showApp: true
                            extra: group.items.length - 1
                            stackKey: group.stacked ? group.modelData.key : ""
                            expands: group.stacked
                            stackCritical: group.items.some(n => Notifications.critical(n))
                            keyScope: view.keyScope
                            onExpandRequested: view.expanded = group.modelData.key
                            onActivated: view.activated()
                        }
                    }
                }
            }
        }
    }
}
