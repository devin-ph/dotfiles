pragma ComponentBehavior: Bound
import QtQuick

// One app's playback stream as a level: its icon (a tap mutes it), its name and what it plays,
// in the Output panel and Settings' Sound page.
LevelSlider {
    id: app
    required property var stream
    readonly property string icon: Mixer.appIcon(stream)
    readonly property string name: Mixer.label(stream)
    // A media player's stream: its track.
    readonly property var player: Media.playerFor(stream)
    // What it plays, unless that only repeats the app's name or says nothing ("Playback",
    // "Audio stream").
    readonly property string playing: player && player.trackTitle ? Media.clean(player.trackTitle)
        : Mixer.detail(stream) !== name && !/^(playback|audio ?stream|playback stream|output)$/i.test(Mixer.detail(stream)) ? Mixer.detail(stream) : ""
    height: 44
    tone: Theme.palette.toneAudio
    level: Mixer.volume(stream); muted: Mixer.muted(stream); canMute: true; context: stream
    Accessible.name: name + " · " + Mixer.reading(stream)
    onMoved: (value, target) => Mixer.setVolume(target, Math.round(value))
    onMuteToggled: Mixer.toggleMute(stream)
    leading: Component {
        Row {
            id: lead
            property color ink
            spacing: 10
            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                width: 26; height: 26; radius: 8
                color: Theme.fade(lead.ink, .12)
                Image {
                    anchors.centerIn: parent
                    visible: !app.muted && app.icon.length > 0
                    width: 18; height: 18
                    sourceSize.width: 36; sourceSize.height: 36
                    source: app.icon; asynchronous: true
                }
                SymbolIcon {
                    anchors.centerIn: parent
                    visible: app.muted || !app.icon.length
                    width: 15; height: 15
                    name: app.muted ? "local/speaker-slash" : "local/music-note"; ink: lead.ink
                }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                width: lead.width - 36
                spacing: 0
                UiText { width: parent.width; text: app.name; role: "body"; strong: true; color: lead.ink; elide: Text.ElideRight }
                UiText {
                    width: parent.width
                    visible: text.length > 0
                    text: app.playing; role: "supporting"; elide: Text.ElideRight
                    color: Theme.fade(lead.ink, .72)
                }
            }
        }
    }
}
