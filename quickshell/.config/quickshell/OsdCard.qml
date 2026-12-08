pragma ComponentBehavior: Bound
import QtQuick
import Quickshell.Widgets

// Interactive tactile OSD pill (GLOSSARY: OSD):
// Shares the Control Centre's recessed ceramic groove + dewdrop tip bead + 3-step recessed ceramic
// profile pills. Hovering holds the pill open (`Osd.setHeld`), clicking the leading volume/mic
// icon toggles mute, clicking/dragging the recessed track adjusts level live, scrolling anywhere
// on the pill steps by ±5%, and profile mode renders 3 directly clickable ceramic pills.
Item {
    id: root
    readonly property bool profile: Osd.kind === "profile"
    readonly property bool mutable: Osd.kind === "volume" || Osd.kind === "microphone"
    readonly property bool adjustable: Osd.steps === 0 && (Osd.kind === "volume" || Osd.kind === "microphone" || Osd.kind === "brightness")
    readonly property Item content: profile ? profileRow : levelRow
    readonly property color tone: Osd.muted ? Theme.palette.muted : Theme.palette.primary
    readonly property bool pointerActive: pillHover.hovered || trackPointer.pressed
    property real wheelDelta: 0

    onPointerActiveChanged: Osd.setHeld(pointerActive)
    Component.onDestruction: Osd.setHeld(false)

    implicitWidth: content.implicitWidth + 32
    implicitHeight: 52

    GlassSurface { anchors.fill: parent; material: "veil"; radius: height / 2; shadow: true }
    Follow { id: levelFill; goal: Osd.value; spec: Theme.springs.glide }

    HoverHandler { id: pillHover }
    WheelHandler {
        enabled: Osd.visible && root.adjustable
        onWheel: event => {
            root.wheelDelta += event.angleDelta.y || -event.angleDelta.x;
            const steps = Math.trunc(root.wheelDelta / 120);
            if (steps) {
                root.wheelDelta -= steps * 120;
                Osd.stepBy(steps * 5);
            }
            event.accepted = true;
        }
    }

    Row {
        id: levelRow
        visible: !root.profile
        anchors.centerIn: parent
        spacing: 12

        // Leading icon button: clickable mute toggle for volume & microphone.
        Item {
            id: muteBtn
            anchors.verticalCenter: parent.verticalCenter
            width: 32; height: 32
            Spring { id: mutePress; value: 1; target: 1; epsilon: .0005 }
            scale: mutePress.value
            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: root.mutable
                    ? Theme.fade(Theme.palette.text, muteMouse.pressed ? Theme.pressedAlpha : muteMouse.containsMouse ? Theme.hoverAlpha : 0)
                    : "transparent"
                Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
            }
            SymbolIcon {
                anchors.centerIn: parent
                width: 18; height: 18
                name: Osd.icon
                ink: root.tone
            }
            MouseArea {
                id: muteMouse
                anchors.fill: parent
                enabled: root.mutable
                hoverEnabled: root.mutable
                cursorShape: root.mutable ? Qt.PointingHandCursor : Qt.ArrowCursor
                onPressed: mutePress.to(.92, Theme.springs.press)
                onReleased: mutePress.to(1, Theme.springs.press)
                onCanceled: mutePress.to(1, Theme.springs.press)
                onClicked: Osd.toggleMute()
            }
        }

        // Tactile track: stepped recessed ceramic slots (keyboard backlight) or draggable
        // recessed ceramic groove with dewdrop tip bead (volume / mic / brightness).
        Item {
            id: barTrack
            anchors.verticalCenter: parent.verticalCenter
            width: 176; height: 24
            readonly property real pad: 3

            Row {
                id: stepsRow
                visible: Osd.steps > 0
                anchors.left: parent.left; anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: 8
                spacing: 5
                Repeater {
                    model: Osd.steps
                    Rectangle {
                        required property int index
                        width: (stepsRow.width - stepsRow.spacing * (Osd.steps - 1)) / Osd.steps
                        height: 8; radius: 4
                        color: index < Osd.step
                            ? root.tone
                            : (Theme.isLight ? Theme.fade(Theme.palette.text, .12) : Theme.fade(Theme.palette.shadow, .46))
                        border.width: index < Osd.step ? 0 : 1
                        border.color: Theme.fade(Theme.palette.text, Theme.isLight ? .08 : .10)
                        Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionPopup } }
                    }
                }
            }

            Item {
                visible: Osd.steps === 0
                anchors.fill: parent
                ClippingRectangle {
                    id: groove
                    anchors.fill: parent
                    radius: height / 2
                    color: Theme.isLight
                        ? Theme.fade(Theme.palette.text, trackPointer.containsMouse ? .13 : .10)
                        : Theme.fade(Theme.palette.shadow, trackPointer.containsMouse ? .42 : .48)
                    border.width: 1
                    border.color: Theme.fade(Theme.palette.text, Theme.isLight ? .08 : .10)
                    Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }

                    // Whisper top inner shadow + bottom highlight rim.
                    Rectangle {
                        anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                        height: 4
                        gradient: Gradient {
                            GradientStop { position: 0.0; color: Theme.fade(Theme.palette.shadow, Theme.isLight ? .14 : .42) }
                            GradientStop { position: 1.0; color: "transparent" }
                        }
                    }
                    Rectangle {
                        anchors.bottom: parent.bottom; anchors.left: parent.left; anchors.right: parent.right
                        height: 1
                        color: Theme.fade(Theme.isLight ? "#ffffff" : Theme.palette.bright, Theme.isLight ? .44 : .06)
                    }

                    // Padded inner accent fill + ceramic dewdrop tip bead.
                    Item {
                        id: fillSlot
                        x: barTrack.pad; y: barTrack.pad
                        width: Math.max(0, groove.width - barTrack.pad * 2)
                        height: Math.max(0, groove.height - barTrack.pad * 2)
                        Rectangle {
                            id: barFill
                            readonly property real ratio: Math.max(0, Math.min(1, levelFill.value / 100))
                            width: Math.max(height, fillSlot.width * ratio)
                            height: fillSlot.height
                            radius: height / 2
                            color: Osd.muted ? Theme.fade(Theme.palette.muted, .42) : root.tone
                            Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionPopup } }

                            Rectangle {
                                anchors.verticalCenter: parent.verticalCenter
                                x: Math.max(3, parent.width - width - 3)
                                width: trackPointer.pressed ? 11 : 10
                                height: Math.max(10, parent.height - 6)
                                radius: width / 2
                                color: Osd.muted
                                    ? Theme.fade(Theme.palette.surface, .75)
                                    : (Theme.isLight ? Theme.palette.surface : Theme.palette.bright)
                                border.width: 1
                                border.color: Theme.fade(Osd.muted ? Theme.palette.muted : root.tone, .36)
                                Behavior on width { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveGlass } }
                                Rectangle {
                                    z: -1
                                    anchors.centerIn: parent
                                    anchors.verticalCenterOffset: 1
                                    width: parent.width + 3; height: parent.height + 3
                                    radius: width / 2
                                    color: Theme.fade(Theme.palette.shadow, Theme.isLight ? .18 : .34)
                                }
                            }
                        }
                    }
                }
                MouseArea {
                    id: trackPointer
                    anchors.fill: parent
                    enabled: root.adjustable
                    hoverEnabled: root.adjustable
                    cursorShape: root.adjustable ? Qt.PointingHandCursor : Qt.ArrowCursor
                    function applyX(px: real): void {
                        const minVal = Osd.kind === "brightness" ? 1 : 0;
                        const span = Math.max(1, barTrack.width - barTrack.pad * 2);
                        const norm = Math.max(0, Math.min(1, (px - barTrack.pad) / span));
                        Osd.adjust(Math.round(minVal + norm * (100 - minVal)));
                    }
                    onPressed: mouse => applyX(mouse.x)
                    onPositionChanged: mouse => { if (pressed) applyX(mouse.x); }
                }
            }
        }

        UiText {
            visible: text.length > 0
            anchors.verticalCenter: parent.verticalCenter
            width: 46
            horizontalAlignment: Text.AlignRight
            text: Osd.text; role: "label"; numeric: /^\d/.test(Osd.text); strong: true
            color: Osd.muted ? Theme.palette.muted : Theme.palette.bright
        }
    }

    // Profile mode: 3 directly clickable recessed ceramic pills (Quiet · Balanced · Perf).
    Row {
        id: profileRow
        visible: root.profile
        anchors.centerIn: parent
        spacing: 12
        UiText {
            anchors.verticalCenter: parent.verticalCenter
            text: "Profile"; role: "overline"
            color: Theme.palette.muted
        }
        IconTrack {
            anchors.verticalCenter: parent.verticalCenter
            interactive: true
            model: Performance.profiles.map(p => ({
                key: p.key,
                symbol: p.symbol,
                label: p.key === "power-saver" ? "Quiet" : p.key === "balanced" ? "Balanced" : "Performance",
                enabled: Performance.supported(p.key)
            }))
            current: Osd.profile
            accent: Theme.palette.primary
            rest: Theme.palette.muted
            onChosen: key => Osd.selectProfile(key)
        }
    }
}
