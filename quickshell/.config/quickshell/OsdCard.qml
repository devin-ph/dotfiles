import QtQuick

// The OSD's content: one glass card with what a key just changed (Osd), as wide as it needs. A
// level is one row: its icon, a bar (a row of steps for the keyboard backlight, lit up to the
// level) and its value. The performance profile is the three profiles as icons, where a tinted
// pill slides to the current one, beside its name: one press of Fn+F5 reads as a step along the
// row. It takes the battery's tone, as the control centre's profile card does.
Item {
    id: root
    readonly property bool profile: Osd.kind === "profile"
    readonly property Item content: profile ? profileRow : levelRow
    implicitWidth: content.implicitWidth + Theme.inset * 2
    implicitHeight: 52
    // The colours the card is drawn with (the probe's surfaces() reports them).
    function colours(): var {
        return {glass: String(surface.color), edge: String(surface.border.color),
            text: String(value.color), level: String(fill.color)};
    }
    GlassSurface { id: surface; anchors.fill: parent; material: "osd" }
    Row {
        id: levelRow
        visible: !root.profile
        anchors.centerIn: parent
        spacing: Theme.headerGap
        SymbolIcon {
            anchors.verticalCenter: parent.verticalCenter
            width: 18; height: 18
            name: Osd.icon
            ink: Osd.muted ? Theme.palette.muted : Theme.palette.toneAudio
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
                        color: index < Osd.step ? Theme.palette.toneAudio : Theme.fade(Theme.palette.text, .10)
                        Behavior on color { ColorAnimation { duration: Theme.motionPopup } }
                    }
                }
            }
            Rectangle {
                visible: Osd.steps === 0
                anchors.fill: parent; radius: 3
                color: Theme.fade(Theme.palette.text, .10)
                Rectangle {
                    id: fill
                    width: Math.max(parent.height, parent.width * Osd.value / 100); height: parent.height; radius: 3
                    color: Osd.muted ? Theme.palette.muted : Theme.palette.toneAudio
                    Behavior on width { NumberAnimation { duration: Theme.motionPopup; easing.type: Easing.OutQuint } }
                }
            }
        }
        UiText {
            id: value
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
