import QtQuick
import QtQuick.Effects

// One of the two layers of the wallpaper picker's backdrop (PickerWindow): a wallpaper filling the
// screen, cropped to cover it as awww shows it. A large wallpaper can take half a second to decode,
// so its thumbnail, blurred, stands in at once, and the wallpaper fades in over it when it is
// ready. Images load one after another, so the wallpaper is asked for only once its stand-in is
// on screen (a stand-in found later leaves a loaded wallpaper alone). `ready` once either is.
Item {
    id: root
    property string path: ""
    property url source
    property url standIn
    property size decode
    // Off while the window is hidden: the wallpaper shows at once.
    property bool animated: true
    readonly property bool matched: asked.toString() === source.toString()
    readonly property bool ready: (matched && full.status === Image.Ready) || stand.status === Image.Ready
    readonly property bool standing: stand.status === Image.Ready || stand.status === Image.Error
        || root.standIn.toString() === ""
    // The wallpaper the full image was asked for. Decided once the bindings of a new path have
    // all settled, so the stand-in is never queued behind the wallpaper's decoding.
    property url asked
    function ask(): void {
        if (source.toString() === "" || (standing && asked.toString() !== source.toString())) asked = source;
    }
    onSourceChanged: Qt.callLater(ask)
    onStandingChanged: Qt.callLater(ask)
    Image {
        id: stand
        anchors.fill: parent
        visible: false
        asynchronous: true; cache: false
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(320, 180)
        source: root.standIn
    }
    MultiEffect {
        anchors.fill: parent
        visible: stand.status === Image.Ready && (!full.visible || full.opacity < 1)
        source: stand
        autoPaddingEnabled: false
        blurEnabled: true
        blur: 1
        blurMax: 32
    }
    Image {
        id: full
        anchors.fill: parent
        asynchronous: true; cache: false
        fillMode: Image.PreserveAspectCrop
        sourceSize: root.decode
        source: root.asked
        visible: root.matched
        opacity: 0
        onStatusChanged: {
            sharpen.stop();
            if (status !== Image.Ready) opacity = 0;
            else if (root.animated && stand.status === Image.Ready) sharpen.start();
            else opacity = 1;
        }
        NumberAnimation { id: sharpen; target: full; property: "opacity"; to: 1; duration: Theme.motionGlow; easing.type: Easing.InOutSine }
    }
}
