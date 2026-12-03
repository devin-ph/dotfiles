import QtQuick
import QtQuick.Layouts

// The line under the input while the noise filter is off: EasyEffects is not running (with a Start
// button), or a microphone the filter does not take is in use. In the Input panel and on Settings'
// Sound page.
RowLayout {
    id: root
    property Item keyScope: null
    visible: Mixer.filterInstalled && !Mixer.filtered
    width: parent ? parent.width : 0
    height: Theme.controlHeight
    spacing: 10
    UiText {
        Layout.leftMargin: 10; Layout.fillWidth: true; Layout.minimumWidth: 0
        text: Mixer.filterSource ? "Noise filter off" : "Noise filter off · EasyEffects is not running"
        elide: Text.ElideRight
    }
    ControlButton {
        visible: !Mixer.filterSource
        enabled: !Mixer.filterStarting
        implicitHeight: 28; padding: 4
        text: "Start"
        Keys.forwardTo: root.keyScope ? [root.keyScope] : []
        Accessible.name: "Start EasyEffects"
        onClicked: Mixer.startFilter()
    }
}
