import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// A dialog over Settings' window, as Windows' Edit IP settings: the window dimmed beneath it (it
// takes no clicks or wheel while the dialog is open), a card in its middle with its title, its
// content (scrolling when taller than the window allows), what went wrong, and Save and Cancel.
// - open() shows it; Cancel, Escape or a click on the dim close it untouched.
// - Save, or Enter where nothing else takes it, asks to `save` while `canSave`; the owner calls
//   done(ok, error): saved, it closes and says `saved`; refused, it stays open and says why (an
//   empty reason: the wrong fields show it).
// Its parent is the window's content (the page's keyScope), so it covers the window, not the page.
FocusScope {
    id: root
    property string title: ""
    property bool canSave: true
    property string error: ""
    property bool busy: false
    default property alias content: body.data
    signal save()
    signal saved()
    signal closed()
    function open(): void { error = ""; busy = false; visible = true; forceActiveFocus(); }
    function close(): void { if (!visible) return; visible = false; closed(); }
    function trySave(): void { if (canSave && !busy) { error = ""; busy = true; save(); } }
    function done(ok: bool, message: string): void { busy = false; if (ok) { close(); saved(); } else error = message; }
    anchors.fill: parent
    visible: false
    z: 50
    opacity: visible ? 1 : 0
    Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
    Keys.onEscapePressed: close()
    Keys.onReturnPressed: trySave()
    Keys.onEnterPressed: trySave()
    // The dim: the window beneath waits.
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, .42)
        MouseArea {
            anchors.fill: parent
            onClicked: root.close()
            onWheel: wheel => wheel.accepted = true
        }
    }
    Rectangle {
        id: card
        anchors.centerIn: parent
        width: 440; height: column.implicitHeight
        radius: Theme.cardRadius + 2
        // Solid: the page must not show through it.
        color: Qt.rgba(Theme.palette.popup.r, Theme.palette.popup.g, Theme.palette.popup.b, 1)
        border.width: 1; border.color: Theme.fade(Theme.palette.text, .1)
        Rectangle { anchors.fill: parent; radius: parent.radius; color: Theme.palette.card }
        // Clicks on the card stay on it.
        MouseArea { anchors.fill: parent; onWheel: wheel => wheel.accepted = false }
        ColumnLayout {
            id: column
            width: parent.width
            spacing: 0
            UiText {
                Layout.fillWidth: true; Layout.margins: 20; Layout.bottomMargin: 12
                text: root.title; role: "title"; color: Theme.palette.bright
            }
            ScrollView {
                id: scroll
                Layout.fillWidth: true
                Layout.preferredHeight: Math.min(body.implicitHeight, root.height - 200)
                clip: true
                contentWidth: availableWidth
                ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
                Column {
                    id: body
                    x: 20; width: scroll.availableWidth - 40
                    spacing: 12
                    bottomPadding: 4
                }
            }
            UiText {
                Layout.fillWidth: true; Layout.leftMargin: 20; Layout.rightMargin: 20; Layout.topMargin: 10
                visible: root.error.length > 0
                text: root.error; color: Theme.palette.warning; wrapMode: Text.Wrap
            }
            RowLayout {
                Layout.fillWidth: true; Layout.margins: 20; Layout.topMargin: 16
                spacing: 8
                Item { Layout.fillWidth: true }
                TonalButton {
                    label: root.busy ? "Saving…" : "Save"
                    tone: Theme.palette.toneConnectivity
                    enabled: root.canSave && !root.busy
                    opacity: enabled || root.busy ? 1 : Theme.disabledOpacity
                    onClicked: root.trySave()
                }
                ControlButton { text: "Cancel"; onClicked: root.close() }
            }
        }
    }
}
