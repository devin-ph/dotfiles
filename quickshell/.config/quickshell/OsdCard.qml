import QtQuick
import QtQuick.Layouts

// The OSD's content: one glass card with the level a key just changed (Osd).
Item {
    id: root
    implicitWidth: 300
    implicitHeight: 56
    // The colours the card is drawn with (the probe's surfaces() reports them).
    function colours(): var {
        return {glass: String(surface.color), edge: String(surface.border.color),
            text: String(label.color), level: String(fill.color)};
    }
    GlassSurface { id: surface; anchors.fill: parent; material: "osd" }
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.inset; anchors.rightMargin: Theme.inset
        spacing: Theme.headerGap
        SymbolIcon {
            Layout.alignment: Qt.AlignVCenter
            implicitWidth: 18; implicitHeight: 18
            name: Osd.icon
            ink: Osd.muted ? Theme.palette.muted : Theme.palette.toneAudio
        }
        Column {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 7
            UiText { id: label; text: Osd.label; role: "label"; strong: true; color: Theme.palette.bright }
            Rectangle {
                width: parent.width; height: 6; radius: 3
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
            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: 52
            horizontalAlignment: Text.AlignRight
            text: Osd.text; role: "title"; numeric: true
            color: Osd.muted ? Theme.palette.muted : Theme.palette.bright
        }
    }
}
