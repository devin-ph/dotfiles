import QtQuick

// The OSD's content: one glass card with what a key just changed (Osd), as wide as it needs. A
// level is one row: its icon, a bar and its value; the keyboard backlight is a row of steps lit
// up to the level, with no value. The performance profile is the three profiles as icons, where a
// tinted pill slides to the current one, beside its name: one press of Fn+F5 reads as a step
// along the row. The volume and the microphone take sound's tone; the brightness, the keyboard
// and the profile take the battery's, as the control centre's Display level does.
Item {
    id: root
    readonly property bool profile: Osd.kind === "profile"
    readonly property Item content: profile ? profileRow : levelRow
    readonly property color tone: Osd.muted ? Theme.palette.muted
        : Osd.kind === "volume" || Osd.kind === "microphone" ? Theme.palette.toneAudio : Theme.palette.toneBattery
    implicitWidth: content.implicitWidth + Theme.inset * 2
    implicitHeight: 52
    GlassSurface { anchors.fill: parent; material: "osd" }
    Row {
        id: levelRow
        visible: !root.profile
        anchors.centerIn: parent
        spacing: Theme.headerGap
        SymbolIcon {
            anchors.verticalCenter: parent.verticalCenter
            width: 18; height: 18
            name: Osd.icon
            ink: root.tone
        }
        Item {
            anchors.verticalCenter: parent.verticalCenter
            width: 160; height: 6
            Row {
                visible: Osd.steps > 0
                anchors.fill: parent
                spacing: 4
                Repeater {
                    model: Osd.steps
                    Rectangle {
                        required property int index
                        width: (parent.width - parent.spacing * (Osd.steps - 1)) / Osd.steps; height: 6; radius: 3
                        color: index < Osd.step ? root.tone : Theme.fade(Theme.palette.text, .10)
                        Behavior on color { ColorAnimation { duration: Theme.motionPopup } }
                    }
                }
            }
            Rectangle {
                visible: Osd.steps === 0
                anchors.fill: parent; radius: 3
                color: Theme.fade(Theme.palette.text, .10)
                Rectangle {
                    width: Math.max(parent.height, parent.width * Osd.value / 100); height: parent.height; radius: 3
                    color: root.tone
                    Behavior on width { NumberAnimation { duration: Theme.motionPopup; easing.type: Easing.OutQuint } }
                }
            }
        }
        UiText {
            visible: text.length > 0
            anchors.verticalCenter: parent.verticalCenter
            width: 48
            horizontalAlignment: Text.AlignRight
            text: Osd.text; role: "title"; numeric: /^\d/.test(Osd.text); strong: true
            color: Osd.muted ? Theme.palette.muted : Theme.palette.bright
        }
    }
    Row {
        id: profileRow
        visible: root.profile
        anchors.centerIn: parent
        spacing: Theme.headerGap
        IconTrack {
            anchors.verticalCenter: parent.verticalCenter
            interactive: false
            model: Performance.profiles.map(p => ({key: p.key, symbol: p.symbol}))
            current: Osd.profile
            accent: Theme.palette.toneBattery
            rest: Theme.palette.muted
        }
        UiText {
            anchors.verticalCenter: parent.verticalCenter
            text: Osd.text; role: "title"; strong: true; color: Theme.palette.bright
        }
    }
}
