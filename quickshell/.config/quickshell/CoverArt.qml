import QtQuick

// Track artwork without flicker: a new image loads behind the current one and crossfades in
// only once it is ready. A brief empty source (players clear their metadata between tracks)
// keeps the last image; the artwork only goes after the source has stayed empty a moment.
Item {
    id: root
    property string source: ""
    property int sourceSize: 192
    property int fillMode: Image.PreserveAspectCrop
    // An image is on screen.
    readonly property bool ready: shown.length > 0
    property string shown: ""
    property bool front: false
    onSourceChanged: {
        if (!source.length) { clear.restart(); return; }
        clear.stop();
        if (source === shown) return;
        const back = front ? a : b;
        back.requested = source;
        back.source = source;
        if (back.status === Image.Ready) settle(back);
    }
    Component.onCompleted: if (source.length && !shown.length && !a.requested.length && !b.requested.length) { a.requested = source; a.source = source; }
    function settle(image: var): void {
        if (image.requested !== source) return;
        front = image === b;
        shown = source;
    }
    Timer { id: clear; interval: 1500; onTriggered: { root.shown = ""; a.requested = b.requested = ""; a.source = ""; b.source = ""; } }
    Image {
        id: a
        property string requested: ""
        anchors.fill: parent
        asynchronous: true; cache: false
        sourceSize.width: root.sourceSize; sourceSize.height: root.sourceSize
        fillMode: root.fillMode
        opacity: root.ready && !root.front ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }
        onStatusChanged: if (status === Image.Ready) root.settle(a)
    }
    Image {
        id: b
        property string requested: ""
        anchors.fill: parent
        asynchronous: true; cache: false
        sourceSize.width: root.sourceSize; sourceSize.height: root.sourceSize
        fillMode: root.fillMode
        opacity: root.ready && root.front ? 1 : 0
        Behavior on opacity { NumberAnimation { duration: 260; easing.type: Easing.OutQuint } }
        onStatusChanged: if (status === Image.Ready) root.settle(b)
    }
}
