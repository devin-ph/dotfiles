pragma ComponentBehavior: Bound
import QtQuick

// The apps on one side of sound: each app playing with its level (a tap on its icon mutes it), or
// each app listening by its icon and name. In the Output and Input panels and on Settings' Sound
// page.
Column {
    id: root
    property Item keyScope: null
    property bool listening: false
    readonly property var streams: listening ? Mixer.listening : Mixer.playback.filter(n => Mixer.available(n))
    readonly property int count: streams.length
    width: parent ? parent.width : 0
    spacing: listening ? 4 : 8
    Repeater {
        model: root.listening ? [] : root.streams
        delegate: AppLevel {
            required property var modelData
            stream: modelData
            width: root.width
            keyScope: root.keyScope
        }
    }
    Repeater {
        model: root.listening ? root.streams : []
        delegate: Row {
            id: app
            required property var modelData
            width: root.width; height: 32; spacing: 10; leftPadding: 10
            AppIcon { id: icon; anchors.verticalCenter: parent.verticalCenter; stream: app.modelData }
            UiText { anchors.verticalCenter: parent.verticalCenter; width: parent.width - parent.leftPadding - icon.width - parent.spacing; text: Mixer.label(app.modelData); role: "body"; strong: true; elide: Text.ElideRight }
        }
    }
}
