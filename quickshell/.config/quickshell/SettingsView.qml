pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

// Settings' content, filling its window: the column of pages on the left (icon and name, the
// page shown selected), the page on the right under its name, scrolling. A page showing a page of
// its own (the Network page's network in use, a Bluetooth device) gives that one's name as
// `crumb`: the title reads ‹ Page › crumb, and ‹ or Escape call the page's back(). Escape on a
// page closes the window.
FocusScope {
    id: root
    focus: true
    // Escape goes back from a page's page of its own first, then closes the window.
    Keys.onEscapePressed: if (!(page.item && page.item.back && page.item.back())) Settings.close()
    readonly property int columnWidth: 212
    readonly property var forward: [root]
    // The window's glass.
    Rectangle {
        anchors.fill: parent
        color: Theme.fade(Theme.palette.popup, .62)
    }
    Column {
        id: nav
        x: 12; y: 12
        width: root.columnWidth - 24
        spacing: 2
        Repeater {
            model: Settings.pages
            delegate: ActionRow {
                required property var modelData
                width: nav.width
                symbol: modelData.symbol
                text: modelData.name
                selected: Settings.page === modelData.key
                Keys.forwardTo: root.forward
                onClicked: Settings.page = modelData.key
            }
        }
    }
    Rectangle {
        x: root.columnWidth
        width: 1; height: parent.height
        color: Theme.fade(Theme.palette.text, .07)
    }
    Item {
        id: content
        x: root.columnWidth + 1
        width: parent.width - x; height: parent.height
        readonly property real pageWidth: Math.min(640, width - 56)
        UiText {
            id: title
            x: 28; y: 18
            visible: !crumbs.visible
            text: Settings.current.name
            role: "value"; color: Theme.palette.bright
        }
        // On a page's page of its own: ‹ the page's name (back) › that one's name.
        Row {
            id: crumbs
            x: 22; y: 18
            visible: page.crumb.length > 0
            spacing: 8
            Row {
                spacing: 2
                SymbolIcon { anchors.verticalCenter: parent.verticalCenter; width: 18; height: 18; name: "local/caret-left"; ink: backHover.hovered ? Theme.palette.bright : Theme.palette.muted }
                UiText { text: Settings.current.name; role: "value"; color: backHover.hovered ? Theme.palette.bright : Theme.palette.muted }
                HoverHandler { id: backHover; cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: page.item.back() }
            }
            UiText { text: "›"; role: "value"; color: Theme.palette.muted }
            UiText { text: page.crumb; role: "value"; color: Theme.palette.bright }
        }
        ScrollView {
            id: scroll
            y: 64
            width: parent.width; height: parent.height - y
            clip: true
            contentWidth: availableWidth
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            Item {
                width: scroll.availableWidth
                implicitHeight: page.implicitHeight + 28
                Loader {
                    id: page
                    // A page of its own opening or closing starts at its top.
                    readonly property string crumb: item && item.crumb ? item.crumb : ""
                    readonly property bool deeper: crumb.length > 0
                    onDeeperChanged: scroll.contentItem.contentY = 0
                    x: 28
                    width: content.pageWidth
                    sourceComponent: ({sound: soundPage, network: networkPage, bluetooth: bluetoothPage, power: powerPage, input: inputPage, about: aboutPage})[Settings.page] || null
                }
            }
        }
    }
    Component { id: soundPage; SoundPage { keyScope: root } }
    Component { id: networkPage; NetworkPage { keyScope: root } }
    Component { id: bluetoothPage; BluetoothPage { keyScope: root } }
    Component { id: powerPage; PowerPage { keyScope: root } }
    Component { id: inputPage; InputPage { keyScope: root } }
    Component { id: aboutPage; AboutPage { keyScope: root } }
}
