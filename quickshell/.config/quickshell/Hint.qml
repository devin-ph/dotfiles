import QtQuick
import Quickshell

// A passive glass label under a control: an optional bold heading and a line or two of text.
PopupWindow {
    id: root
    required property Item owner
    property string text: ""
    property string heading: ""
    property bool requested: false
    property bool ready: false
    // Held back after a sheet closes until the pointer leaves the control: a hint mapped as the
    // sheet unmaps is drawn by Hyprland with the closing sheet's last frame, squashed to its size.
    property bool suppressed: false
    readonly property bool permitted: requested && !suppressed && text.length > 0 && Theme.visibleSheets === 0
    visible: permitted && ready
    onRequestedChanged: if (!requested) suppressed = false
    Connections {
        target: Theme
        function onVisibleSheetsChanged(): void { if (root.requested && Theme.visibleSheets === 0) root.suppressed = true; }
    }
    anchor.item: owner
    anchor.rect.x: owner.width / 2
    anchor.rect.y: owner.height + Theme.gap
    anchor.edges: Edges.Top | Edges.Left
    anchor.gravity: Edges.Bottom
    grabFocus: false
    mask: Region {} // Hints never receive pointer input or take a grab.
    color: "transparent"
    implicitWidth: content.width + 22
    implicitHeight: content.implicitHeight + 14
    onPermittedChanged: {
        ready = false;
        if (permitted) showDelay.restart();
        else showDelay.stop();
    }
    onVisibleChanged: if (visible) { body.opacity = 0; body.y = -3; reveal.restart(); }
    Timer { id: showDelay; interval: Theme.hintDelay; onTriggered: root.ready = true }
    ParallelAnimation {
        id: reveal
        NumberAnimation { target: body; property: "opacity"; to: 1; duration: Theme.motionPopup; easing.type: Easing.OutCubic }
        NumberAnimation { target: body; property: "y"; to: 0; duration: Theme.motionPopup; easing.type: Easing.OutCubic }
    }
    Item {
        id: body
        width: root.width; height: root.height
        GlassSurface { anchors.fill: parent; material: "hint" }
        TextMetrics { id: summaryMetrics; font: label.font; text: root.text }
        Column {
            id: content
            x: 11; y: 7
            width: Math.min(340, Math.ceil(Math.max(title.implicitWidth, root.heading.length ? summaryMetrics.advanceWidth : label.implicitWidth)))
            spacing: root.heading.length ? 2 : 0
            UiText {
                id: title
                width: parent.width
                visible: text.length > 0
                text: root.heading; role: "body"; strong: true; color: Theme.palette.bright
                wrapMode: Text.NoWrap; elide: Text.ElideRight
            }
            UiText {
                id: label
                width: parent.width
                text: root.text; role: "body"
                wrapMode: Text.Wrap
                maximumLineCount: root.heading.length ? 1 : 2
                elide: Text.ElideRight
                color: root.heading.length ? Theme.palette.muted : Theme.palette.text
            }
        }
    }
}
