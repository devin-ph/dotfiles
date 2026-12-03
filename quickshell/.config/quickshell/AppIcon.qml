import QtQuick

// A listening app's icon on a small tinted square (its own icon, else a microphone): the Input
// panel's and Settings' Sound page's rows of apps using the microphone.
Rectangle {
    id: root
    required property var stream
    readonly property string icon: Mixer.appIcon(stream)
    width: 22; height: 22; radius: 7
    color: Theme.fade(Theme.palette.toneAudio, .12)
    Image { anchors.centerIn: parent; visible: root.icon.length > 0; width: 15; height: 15; sourceSize.width: 30; sourceSize.height: 30; source: root.icon; asynchronous: true }
    SymbolIcon { anchors.centerIn: parent; visible: !root.icon.length; width: 13; height: 13; name: "local/microphone"; ink: Theme.palette.toneAudio }
}
