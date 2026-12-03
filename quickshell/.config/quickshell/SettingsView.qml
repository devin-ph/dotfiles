pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls

// Settings' content, filling its window: the column of pages on the left (icon and name, the
// page shown selected), the page on the right under its name, scrolling. Escape closes the window.
FocusScope {
    id: root
    focus: true
    Keys.onEscapePressed: Settings.close()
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
            text: Settings.current.name
            role: "value"; color: Theme.palette.bright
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
                    x: 28
                    width: content.pageWidth
                    sourceComponent: ({sound: soundPage})[Settings.page] || null
                }
            }
        }
    }
    Component { id: soundPage; SoundPage { keyScope: root } }
}
