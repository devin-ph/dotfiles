import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland

// Native Polkit Prompt (S22, DESIGN.md §6.4): a centred 400 px Washi surface dialog over a soft
// polarity-adaptive dim backdrop. Layer namespace q0-polkit (blurred by hypr/rules.lua with
// ignore_alpha = 0.2 so only the Washi card blurs). Enter submits, Escape cancels. Zero Hints.
PanelWindow {
    id: root
    screen: Quickshell.screens.find(s => Hyprland.focusedMonitor && s.name === Hyprland.focusedMonitor.name)
        || Quickshell.screens[0] || null
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "q0-polkit"
    WlrLayershell.keyboardFocus: Polkit.active ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    visible: Polkit.active || card.opacity > 0

    property bool revealPassword: false
    property real shakeX: 0

    function submitForm(): void {
        if (Polkit.submitting || !Polkit.active) return;
        Polkit.submit(passInput.text);
    }

    Connections {
        target: Polkit
        function onActiveChanged(): void {
            if (Polkit.active) {
                passInput.text = "";
                root.revealPassword = false;
                root.shakeX = 0;
                drop.jump(-8);
                drop.to(0, Theme.springs.bloom);
                Qt.callLater(() => passInput.forceActiveFocus());
            }
        }
        function onAuthFailed(): void {
            passInput.text = "";
            shakeAnim.restart();
            Qt.callLater(() => passInput.forceActiveFocus());
        }
    }

    Spring { id: drop; value: 0; target: 0; epsilon: .02 }

    SequentialAnimation {
        id: shakeAnim
        NumberAnimation { target: root; property: "shakeX"; to: -7; duration: 48; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeX"; to: 7; duration: 64; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeX"; to: -4; duration: 56; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeX"; to: 4; duration: 52; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeX"; to: 0; duration: 48; easing.type: Easing.OutQuad }
    }

    // Soft polarity-adaptive dim backdrop (strictly < 0.2 so Hyprland ignore_alpha keeps it crisp).
    Rectangle {
        anchors.fill: parent
        color: Theme.fade(Theme.isLight ? Theme.roles.background : Theme.roles.shadow, Theme.isLight ? 0.14 : 0.18)
        opacity: card.opacity
    }

    Item {
        id: card
        width: 400
        height: content.implicitHeight + Theme.inset * 2
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: root.shakeX
        y: Math.round((parent.height - height) * 0.44) + drop.value
        opacity: Polkit.active ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Polkit.active ? Theme.motionGlassFade : Theme.motionClose
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Theme.curveGlass
            }
        }

        GlassSurface {
            anchors.fill: parent
            material: "washi"
            radius: Theme.sheetRadius
            shadow: true
        }

        Column {
            id: content
            x: Theme.inset; y: Theme.inset
            width: card.width - Theme.inset * 2
            spacing: Theme.sectionGap

            // Shield icon (Phosphor duotone) + Lora Editorial Serif heading.
            Row {
                width: parent.width
                spacing: 12
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 40; height: 40; radius: Theme.cardRadius
                    color: Theme.fade(Theme.palette.primary, Theme.selectedAlpha)
                    SymbolIcon {
                        anchors.centerIn: parent
                        width: 22; height: 22
                        name: "local/shield-check"
                        filled: true
                        ink: Theme.palette.primary
                    }
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 52
                    spacing: 2
                    UiText {
                        width: parent.width
                        text: "Authentication Required"
                        role: "serif"
                        font.pixelSize: 19
                        color: Theme.palette.bright
                        elide: Text.ElideRight
                    }
                    UiText {
                        visible: Polkit.actionId.length > 0
                        width: parent.width
                        text: Polkit.actionId
                        role: "caption"
                        face: "mono"
                        elide: Text.ElideMiddle
                    }
                }
            }

            // Requesting action message.
            UiText {
                width: parent.width
                visible: Polkit.message.length > 0
                text: Polkit.message
                role: "body"
                color: Theme.palette.text
                wrapMode: Text.WordWrap
                lineHeight: 1.4
            }

            // Unboxed ruled password input (key icon left, eye/eye-slash toggle right, 1px -> 2px rule).
            Column {
                width: parent.width
                spacing: 6

                Item {
                    id: fieldBox
                    width: parent.width
                    height: Theme.controlHeight + 6

                    SymbolIcon {
                        id: keyIcon
                        anchors.left: parent.left
                        anchors.leftMargin: 2
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: -2
                        width: 17; height: 17
                        name: "local/key"
                        ink: Polkit.failed ? Theme.palette.critical
                            : passInput.activeFocus ? Theme.palette.primary
                            : Theme.palette.muted
                    }

                    TextInput {
                        id: passInput
                        anchors.left: keyIcon.right; anchors.leftMargin: 10
                        anchors.right: eyeBtn.visible ? eyeBtn.left : parent.right
                        anchors.rightMargin: eyeBtn.visible ? 6 : 2
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: -2
                        focus: true
                        clip: true
                        enabled: !Polkit.submitting
                        echoMode: Polkit.isPassword && !root.revealPassword ? TextInput.Password : TextInput.Normal
                        color: Theme.palette.bright
                        selectionColor: Theme.roles.selection
                        selectedTextColor: Theme.roles.on_selection
                        font.family: Theme.uiFont
                        font.pixelSize: Theme.typeScale.title
                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Escape) {
                                Polkit.cancel();
                                event.accepted = true;
                            } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                root.submitForm();
                                event.accepted = true;
                            }
                        }
                        UiText {
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !passInput.text.length
                            text: Polkit.inputPrompt.replace(/:\s*$/, "") || "Password"
                            role: "title"
                            color: Theme.palette.muted
                            font.weight: Font.Normal
                        }
                    }

                    Rectangle {
                        id: eyeBtn
                        visible: Polkit.isPassword
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.verticalCenterOffset: -2
                        width: 28; height: 28
                        radius: Theme.markRadius
                        color: eyeHover.hovered ? Theme.fade(Theme.palette.text, Theme.hoverAlpha) : "transparent"
                        SymbolIcon {
                            anchors.centerIn: parent
                            width: 16; height: 16
                            name: root.revealPassword ? "local/eye-slash" : "local/eye"
                            ink: eyeHover.hovered ? Theme.palette.text : Theme.palette.muted
                        }
                        HoverHandler { id: eyeHover }
                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.revealPassword = !root.revealPassword
                        }
                        Accessible.role: Accessible.Button
                        Accessible.name: root.revealPassword ? "Hide password" : "Show password"
                    }

                    // Idle 1 px hairline rule.
                    Rectangle {
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        height: 1
                        color: Theme.palette.divider
                    }

                    // Focused 2 px mineral-ink rule (shifts to critical on auth failure).
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        width: passInput.activeFocus || Polkit.failed ? parent.width : 0
                        height: 2
                        radius: 1
                        color: Polkit.failed ? Theme.palette.critical : Theme.palette.primary
                        opacity: passInput.activeFocus || Polkit.failed ? 1 : 0
                        Behavior on width { NumberAnimation { duration: Theme.motionPopup; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveGlass } }
                        Behavior on opacity { NumberAnimation { duration: Theme.motionFast } }
                    }
                }

                // Quiet error text on authentication failure.
                UiText {
                    width: parent.width
                    visible: Polkit.errorMessage.length > 0
                    text: Polkit.errorMessage
                    role: "supporting"
                    color: Theme.palette.critical
                    wrapMode: Text.WordWrap
                }
            }

            // Action buttons: Cancel + Authenticate.
            Row {
                anchors.right: parent.right
                spacing: Theme.gap

                ControlButton {
                    implicitWidth: cancelLabel.implicitWidth + 28
                    implicitHeight: Theme.controlHeight
                    enabled: !Polkit.submitting
                    onClicked: Polkit.cancel()
                    contentItem: Item {
                        UiText {
                            id: cancelLabel
                            anchors.centerIn: parent
                            text: "Cancel"
                            role: "body"
                            color: Theme.palette.text
                        }
                    }
                }

                PrimaryButton {
                    text: Polkit.submitting ? "Verifying…" : "Authenticate"
                    enabled: !Polkit.submitting && Polkit.active && passInput.text.length > 0
                    onClicked: root.submitForm()
                }
            }
        }
    }
}
