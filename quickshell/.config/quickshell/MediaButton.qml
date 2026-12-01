import QtQuick
import QtQuick.Layouts
import QtQuick.Effects

// Now playing in the right island: the live spectrum and the track title, which scrolls when
// it overflows and fades out at the clipped edges. The button grows in when a player starts
// and folds away when playback stops, on the islands' resize spring.
ControlButton {
    id: root
    property string title: Media.barTitle
    // The last title stays on screen while the button folds away.
    property string shownTitle: ""
    property string playerKey: Media.barPlayer ? Media.barPlayer.dbusName : ""
    property bool playing: Media.playing
    property real offset: 0
    leftPadding: 9; rightPadding: 10
    // The title takes at most 150 px; a longer one scrolls.
    readonly property real titleWidth: Math.min(150, label.implicitWidth)
    readonly property real fullWidth: Math.ceil(Math.max(76, titleWidth + equalizer.width + 6 + leftPadding + rightPadding))
    readonly property real wanted: playing ? fullWidth : 0
    Spring { id: size; epsilon: .3 }
    property bool seeded: false
    Component.onCompleted: { size.jump(wanted); seeded = true; if (title.length) shownTitle = title; }
    onWantedChanged: if (seeded) size.to(wanted, Theme.springs.move); else size.jump(wanted)
    readonly property real overflow: Math.max(0, label.implicitWidth - viewport.width)
    readonly property bool scrolling: playing && overflow > 1
    // The media sheet's tone.
    accent: Media.tone
    compact: true
    islandHighlight: true
    visible: size.value > .5
    opacity: Math.max(0, Math.min(1, size.value / 60))
    implicitWidth: Math.round(size.value)
    Layout.preferredWidth: implicitWidth
    hint: shownTitle + (Media.barPlayer && Media.barPlayer.trackArtist ? "\n" + Media.clean(Media.barPlayer.trackArtist) : "")
    ink: Theme.palette.text
    Accessible.name: "Media · " + shownTitle
    onTitleChanged: { if (title.length) shownTitle = title; restartScroll(); }
    onPlayerKeyChanged: restartScroll()
    onOverflowChanged: restartScroll()
    function restartScroll(): void { travel.stop(); offset = 0; if (scrolling) travel.start(); }
    onScrollingChanged: restartScroll()
    SequentialAnimation {
        id: travel
        loops: Animation.Infinite
        paused: root.hovered && running
        PauseAnimation { duration: 1800 }
        NumberAnimation { target: root; property: "offset"; from: 0; to: root.overflow; duration: Math.max(1, root.overflow / 32 * 1000); easing.type: Easing.InOutSine }
        PauseAnimation { duration: 1400 }
        NumberAnimation { target: root; property: "offset"; to: 0; duration: Math.max(1, root.overflow / 40 * 1000); easing.type: Easing.InOutSine }
    }
    contentItem: Item {
        clip: true
        Row {
            anchors.verticalCenter: parent.verticalCenter
            x: Math.max(0, (parent.width - width) / 2)
            spacing: 6
            // The live spectrum when cava is there, else the plain equalizer.
            Loader {
                id: equalizer
                anchors.verticalCenter: parent.verticalCenter
                sourceComponent: AudioSpectrum.available ? spectrum : bouncing
            }
            Item {
                id: viewport
                anchors.verticalCenter: parent.verticalCenter
                width: root.titleWidth
                height: 20; clip: true
                // Soft edges where the title is clipped.
                layer.enabled: root.overflow > 1
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: fadeMask
                    maskThresholdMin: .5
                    maskSpreadAtMin: 1
                }
                UiText { id: label; x: -root.offset; anchors.verticalCenter: parent.verticalCenter; text: root.shownTitle; color: root.ink }
            }
        }
        Component { id: spectrum; SpectrumBars { color: root.accent } }
        Component { id: bouncing; Equalizer { playing: root.playing; color: root.accent } }
        Rectangle {
            id: fadeMask
            width: viewport.width; height: viewport.height
            visible: false; layer.enabled: true
            readonly property real edge: Math.min(.18, 16 / Math.max(1, width))
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Qt.rgba(0, 0, 0, root.offset > 1 ? 0 : 1) }
                GradientStop { position: fadeMask.edge; color: "black" }
                GradientStop { position: 1 - fadeMask.edge; color: "black" }
                GradientStop { position: 1; color: Qt.rgba(0, 0, 0, root.offset < root.overflow - 1 ? 0 : 1) }
            }
        }
    }
}
