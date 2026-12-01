pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects

// The media sheet, opened from now playing on the bar: the media deck, and under it the lyrics
// of what it shows. No heading: the app and the artwork say what it is, and the artwork, heavily
// blurred, tints the whole glass. Escape, a click outside or now playing close it; the bar's
// cluster switches to the control centre.
PopupSheet {
    id: root
    headed: false
    title: "Media"
    tone: Theme.palette.toneMedia
    readonly property var player: deck.player
    // Whether the open sheet shows lyrics (for inspection).
    property bool lyricsShown: false
    // From now playing: a second click closes it.
    function open(): void {
        if (shown) { dismiss(); return; }
        deck.reset();
        UpNext.ask();
        present();
    }
    // The media deck outlives the sheet's body, which is built afresh at each opening: built once,
    // it keeps its artwork and player, and the body borrows it while it shows.
    Item {
        id: deckHome
        visible: false
        MediaDeck { id: deck; keyScope: root.keyScope }
    }
    backdrop: Item {
        Item {
            anchors.fill: parent
            opacity: ambient.ready ? .45 : 0
            Behavior on opacity { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
            layer.enabled: true
            layer.effect: MultiEffect {
                maskEnabled: true; maskSource: glassMask
                blurEnabled: true; blur: .85; blurMax: 32; saturation: -.7
                autoPaddingEnabled: false
            }
            CoverArt { id: ambient; anchors.fill: parent; anchors.margins: -40; source: deck.art; sourceSize: 128 }
        }
        Rectangle { id: glassMask; anchors.fill: parent; radius: Theme.sheetRadius; visible: false; layer.enabled: true }
    }
    sheetBody: Item {
        id: body
        width: parent ? parent.width : 0
        // The glass springs to its new height when lyrics arrive or go; the window keeps the
        // larger height meanwhile.
        readonly property real target: slot.height + (lyrics.shown ? Theme.sectionGap + lyrics.implicitHeight : 0)
        Spring { id: grow; epsilon: .1 }
        property real from: 0
        property bool ready: false
        implicitHeight: grow.value
        readonly property real reserveHeight: grow.running ? Math.ceil(Math.max(target, from) * 1.01) : target
        onTargetChanged: { from = grow.value; if (ready) grow.to(target, Theme.springs.height); else grow.jump(target); }
        Component.onCompleted: { grow.jump(target); ready = true; }
        // The rows the sheet brings in one by one as it opens: the deck's parts, then the lyrics.
        readonly property var rows: deck.rows.concat([lyricsRow])
        Binding { target: root; property: "lyricsShown"; value: lyrics.shown }
        Item {
            id: slot
            width: parent.width
            height: deck.implicitHeight
            property Item home: null
            Component.onCompleted: { home = deck.parent; deck.parent = slot; deck.width = Qt.binding(() => slot.width); }
            Component.onDestruction: if (deck.parent === slot) deck.parent = home;
        }
        Item {
            id: lyricsRow
            y: slot.height + Theme.sectionGap
            width: parent.width; height: lyrics.implicitHeight
            LyricsView {
                id: lyrics
                anchors.fill: parent
                player: deck.player
                opacity: shown ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
            }
        }
    }
}
