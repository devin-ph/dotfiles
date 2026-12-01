pragma ComponentBehavior: Bound
import QtQuick

// The performance profile in the control centre: the current profile's name over three icon
// segments; a tinted pill springs to the chosen one.
FocusScope {
    id: root
    property color tone: Theme.palette.toneBattery
    // The sheet's key scope: Escape and Tab reach the sheet from any control in here.
    property Item keyScope: null
    Keys.forwardTo: keyScope ? [keyScope] : []
    readonly property int index: Performance.profiles.findIndex(p => p.key === Performance.selected)
    readonly property var current: index >= 0 ? Performance.profiles[index] : null
    implicitHeight: 72
    activeFocusOnTab: true
    Accessible.role: Accessible.RadioButton
    Accessible.name: "Performance profile · " + (current ? current.label : "")
    function step(delta: int): void {
        for (let i = Math.max(0, index) + delta; i >= 0 && i < Performance.profiles.length; i += delta)
            if (Performance.supported(Performance.profiles[i].key)) { Performance.setProfile(Performance.profiles[i].key); return; }
    }
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Left) step(-1);
        else if (event.key === Qt.Key_Right) step(1);
        else { event.accepted = false; return; }
        event.accepted = true;
    }
    Rectangle {
        anchors.fill: parent
        radius: Theme.cardRadius
        color: Theme.palette.card
        border.width: root.activeFocus && root.focusReason !== Qt.MouseFocusReason ? Theme.focusWidth : 1
        border.color: root.activeFocus && root.focusReason !== Qt.MouseFocusReason ? Theme.palette.focus : Theme.fade(Theme.palette.text, .05)
    }
    UiText {
        id: name
        x: 12; y: 11
        width: parent.width - 24 - (limited.visible ? limited.width + Theme.gap : 0)
        text: root.current ? root.current.label : ""
        role: "label"; strong: true; color: Theme.palette.bright; elide: Text.ElideRight
        property bool ready: false
        Component.onCompleted: ready = true
        onTextChanged: if (ready) renamed.restart()
        transform: Translate { id: nameShift }
        ParallelAnimation {
            id: renamed
            NumberAnimation { target: name; property: "opacity"; from: 0; to: 1; duration: 200; easing.type: Easing.OutCubic }
            NumberAnimation { target: nameShift; property: "y"; from: 3; to: 0; duration: 200; easing.type: Easing.OutCubic }
        }
    }
    // The firmware holding performance back (on a lap, running hot): the reason in its hint.
    SymbolIcon {
        id: limited
        visible: Performance.degraded.length > 0
        x: parent.width - 10 - width; y: 11
        width: 16; height: 16
        name: "dialog-warning"; ink: Theme.palette.warning
        Accessible.name: Performance.degraded
        MouseArea { id: limitedPointer; anchors.fill: parent; hoverEnabled: true }
        Hint { owner: limited; requested: limitedPointer.containsMouse; text: Performance.degraded }
    }
    Item {
        id: segments
        x: 8; y: parent.height - 8 - height
        width: parent.width - 16; height: 30
        readonly property real slot: (width - 4) / Math.max(1, Performance.profiles.length)
        Rectangle { anchors.fill: parent; radius: Theme.cardRadius; color: Theme.fade(Theme.palette.text, .06) }
        Spring { id: pill; epsilon: .002 }
        property bool seeded: false
        Connections {
            target: root
            function onIndexChanged(): void { if (segments.seeded) pill.to(Math.max(0, root.index), Theme.springs.move); else pill.jump(Math.max(0, root.index)); }
        }
        Component.onCompleted: { pill.jump(Math.max(0, root.index)); seeded = true; }
        Rectangle {
            visible: root.index >= 0
            x: 2 + pill.value * segments.slot; y: 2
            width: segments.slot; height: segments.height - 4
            radius: Theme.controlRadius
            color: Theme.fade(root.tone, Theme.selectedAlpha)
        }
        Row {
            x: 2; y: 2
            Repeater {
                model: Performance.profiles
                delegate: Item {
                    id: segment
                    required property var modelData
                    required property int index
                    readonly property bool selected: index === root.index
                    readonly property bool usable: Performance.supported(modelData.key)
                    width: segments.slot; height: segments.height - 4
                    opacity: usable ? 1 : Theme.disabledOpacity
                    Rectangle {
                        anchors.fill: parent; radius: Theme.controlRadius
                        color: Theme.fade(Theme.palette.text, mouse.containsMouse && !segment.selected && segment.usable ? Theme.hoverAlpha : 0)
                        Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
                    }
                    SymbolIcon {
                        anchors.centerIn: parent
                        width: 16; height: 16
                        name: segment.modelData.symbol; filled: segment.selected
                        ink: segment.selected ? root.tone : Theme.palette.muted
                    }
                    MouseArea {
                        id: mouse
                        anchors.fill: parent; hoverEnabled: true
                        enabled: segment.usable
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Performance.setProfile(segment.modelData.key)
                    }
                    Hint { owner: segment; requested: mouse.containsMouse && !segment.selected; text: segment.modelData.label }
                }
            }
        }
    }
}
