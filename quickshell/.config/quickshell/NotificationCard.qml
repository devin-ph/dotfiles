pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

// One notification (Notifications): a toast on its own glass, or a card of the control centre on
// the sheet's glass, alone or on top of a collapsed notification stack. Cards that name their app
// (toasts, collapsed stacks) carry an app line: icon, name, the stack's "+N", time and dismiss;
// the others put time and dismiss beside the summary. A picture shows only when the notification
// has one of its own. Critical notifications (or a stack holding one) are edged and marked with
// the error role. A click activates it (its handler or its app, then its default action), or
// expands a collapsed stack; the close button, a middle or a right click dismiss it (or the
// whole collapsed stack). Other actions are buttons.
Item {
    id: card
    property var notification: null
    property bool popup: true
    // The sheet that routes Escape and Tab (control centre cards forward their keys to it).
    property Item keyScope: null
    // The app line on top: toasts and collapsed stacks, where no header names the app.
    property bool showApp: popup
    // How many more notifications a collapsed stack holds under this one.
    property int extra: 0
    // A collapsed stack's key: dismissing clears the whole stack.
    property string stackKey: ""
    // A click expands the stack (expandRequested) instead of activating.
    property bool expands: false
    property bool stackCritical: false
    signal expandRequested()
    // A left click activated the notification (the control centre closes its sheet).
    signal activated()
    readonly property bool critical: stackCritical || Notifications.critical(notification)
    readonly property string picture: Notifications.pictureFor(notification)
    // A wide preview above the text instead of the small thumbnail beside it (hint x-q0-preview:
    // Capture's screenshots), fitted to its shape on a dark well.
    readonly property bool preview: picture.length > 0 && !!notification && notification.hints["x-q0-preview"] === true
    // A short figure at the end of the title line (hint x-q0-detail: a capture's size).
    readonly property string detail: notification && typeof notification.hints["x-q0-detail"] === "string" ? notification.hints["x-q0-detail"] : ""
    readonly property string appIcon: Notifications.appIconFor(notification)
    readonly property string appName: notification ? Notifications.appLabel(notification) : ""
    readonly property var buttons: notification ? notification.actions.filter(a => a.identifier !== "default" && a.text.length > 0) : []
    readonly property bool hovered: pointer.containsMouse
    readonly property real margin: popup ? Theme.inset : Theme.inset * .75
    implicitWidth: 360
    implicitHeight: content.implicitHeight + margin * 2
    function dismiss(): void {
        if (stackKey) Notifications.clear(stackKey); else Notifications.dismiss(notification);
    }
    // The colours the card is drawn with (the probe's surfaces() reports them).
    function colours(): var {
        return {glass: String(surface.color), edge: String(surface.border.color), text: String(summary.color),
            body: String(body.color), mark: String(mark.color), markVisible: mark.visible};
    }
    GlassSurface {
        id: surface
        anchors.fill: parent
        material: card.popup ? "osd" : "control"
        radius: card.popup ? Theme.sheetRadius : Theme.cardRadius
        color: card.popup ? Theme.palette.popup : Theme.palette.card
        border.color: card.critical ? Theme.fade(Theme.palette.critical, .6) : card.popup ? Theme.palette.edge : Theme.fade(Theme.palette.text, .05)
    }
    // Hover and press: the shell's neutral wash over the card, as on every other control.
    Rectangle {
        anchors.fill: parent
        radius: surface.radius
        color: Theme.fade(Theme.palette.text, pointer.pressed ? Theme.pressedAlpha : card.hovered ? Theme.hoverAlpha : 0)
        Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
    }
    // The critical mark: a bar in the error role along the leading edge.
    Rectangle {
        id: mark
        visible: card.critical
        x: 1; y: Theme.sheetRadius / 2
        width: 3; height: parent.height - Theme.sheetRadius
        radius: 1.5
        color: Theme.palette.critical
    }
    MouseArea {
        id: pointer
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button !== Qt.LeftButton) card.dismiss();
            else if (card.expands) card.expandRequested();
            else { Notifications.activate(card.notification); card.activated(); }
        }
    }
    ColumnLayout {
        id: content
        anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
        anchors.margins: card.margin
        spacing: Theme.tightGap
        RowLayout {
            visible: card.showApp
            Layout.fillWidth: true
            Layout.preferredHeight: 22
            spacing: Theme.gap
            Image {
                visible: card.appIcon.length > 0 && !card.critical
                Layout.preferredWidth: 14; Layout.preferredHeight: 14
                sourceSize.width: 28; sourceSize.height: 28
                source: card.appIcon; asynchronous: true
            }
            SymbolIcon {
                visible: card.critical
                implicitWidth: 12; implicitHeight: 12
                name: "dialog-warning"; ink: Theme.palette.critical
            }
            UiText {
                Layout.minimumWidth: 0
                Layout.fillWidth: card.extra === 0
                text: card.appName
                role: "caption"; elide: Text.ElideRight
            }
            Rectangle {
                visible: card.extra > 0
                implicitWidth: more.implicitWidth + 12; implicitHeight: 18
                radius: height / 2
                color: Theme.fade(Theme.palette.text, .08)
                UiText { id: more; anchors.centerIn: parent; text: "+" + card.extra; role: "caption"; numeric: true }
            }
            Item { visible: card.extra > 0; Layout.fillWidth: true }
            UiText {
                text: Notifications.since(card.notification, Notifications.now)
                role: "caption"; numeric: true
            }
            ControlButton {
                Keys.forwardTo: card.keyScope ? [card.keyScope] : []
                Layout.preferredWidth: 22; Layout.preferredHeight: 22
                symbolSize: 12; padding: 2
                symbol: "window-close"; category: "ui"
                hint: card.stackKey ? "Clear " + card.appName : "Dismiss"
                Accessible.name: card.stackKey ? "Clear " + card.appName : "Dismiss " + (card.notification ? card.notification.summary : "")
                onClicked: card.dismiss()
            }
        }
        ClippingRectangle {
            id: previewWell
            visible: card.preview && previewImage.status !== Image.Error
            Layout.fillWidth: true
            Layout.topMargin: card.showApp ? 2 : 0
            Layout.bottomMargin: 4
            readonly property real aspect: previewImage.implicitWidth > 0 ? previewImage.implicitHeight / previewImage.implicitWidth : .5625
            Layout.preferredHeight: Math.round(Math.max(72, Math.min(180, width * aspect)))
            radius: Theme.controlRadius + 1
            color: Theme.fade(Theme.roles.background, .6)
            border.width: 1
            border.color: Theme.fade(Theme.palette.text, .08)
            Image {
                id: previewImage
                anchors.fill: parent
                anchors.margins: 1
                source: card.preview ? card.picture : ""
                sourceSize.width: 720
                fillMode: Image.PreserveAspectFit
                asynchronous: true
                smooth: true; mipmap: true
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: Theme.headerGap
            Image {
                Layout.alignment: Qt.AlignTop
                Layout.preferredWidth: 40; Layout.preferredHeight: 40
                visible: card.picture.length > 0 && !card.preview && status !== Image.Error
                source: card.picture
                sourceSize.width: 80; sourceSize.height: 80
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true
            }
            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.alignment: Qt.AlignTop
                spacing: 3
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Theme.gap
                    SymbolIcon {
                        visible: card.critical && !card.showApp
                        Layout.alignment: Qt.AlignTop; Layout.topMargin: 3
                        implicitWidth: 12; implicitHeight: 12
                        name: "dialog-warning"; ink: Theme.palette.critical
                    }
                    UiText {
                        id: summary
                        Layout.fillWidth: true; Layout.minimumWidth: 0
                        Layout.alignment: Qt.AlignTop
                        text: card.notification ? card.notification.summary : ""
                        role: "label"; strong: true
                        elide: Text.ElideRight; maximumLineCount: 2; wrapMode: Text.Wrap
                        color: Theme.palette.bright
                    }
                    UiText {
                        visible: card.detail.length > 0
                        Layout.alignment: Qt.AlignVCenter
                        text: card.detail
                        role: "caption"; numeric: true
                    }
                    UiText {
                        visible: !card.showApp; Layout.alignment: Qt.AlignTop; Layout.topMargin: 2
                        text: Notifications.since(card.notification, Notifications.now)
                        role: "caption"; numeric: true
                    }
                    ControlButton {
                        visible: !card.showApp; Layout.alignment: Qt.AlignTop; Layout.topMargin: -2
                        Keys.forwardTo: card.keyScope ? [card.keyScope] : []
                        Layout.preferredWidth: 22; Layout.preferredHeight: 22
                        symbolSize: 12; padding: 2
                        symbol: "window-close"; category: "ui"
                        hint: card.stackKey ? "Clear " + card.appName : "Dismiss"
                        Accessible.name: card.stackKey ? "Clear " + card.appName : "Dismiss " + (card.notification ? card.notification.summary : "")
                        onClicked: card.dismiss()
                    }
                }
                UiText {
                    id: body
                    Layout.fillWidth: true
                    visible: text.length > 0
                    text: Notifications.bodyText(card.notification)
                    textFormat: Text.StyledText
                    role: "body"
                    wrapMode: Text.Wrap; elide: Text.ElideRight; maximumLineCount: card.popup ? 4 : 3
                    color: Theme.palette.muted
                }
                Flow {
                    Layout.fillWidth: true
                    Layout.topMargin: Theme.tightGap
                    visible: card.buttons.length > 0
                    spacing: Theme.gap
                    Repeater {
                        model: card.buttons
                        delegate: ControlButton {
                            id: action
                            required property var modelData
                            Keys.forwardTo: card.keyScope ? [card.keyScope] : []
                            text: modelData.text
                            implicitHeight: 28
                            // As wide as its text ("Browse directory"), within reason.
                            readonly property TextMetrics metrics: TextMetrics {
                                font.family: Theme.uiFont; font.pixelSize: Theme.typeScale.body; font.weight: Font.DemiBold
                                text: action.text
                            }
                            implicitWidth: Math.min(220, Math.max(90, Math.ceil(metrics.width) + 28))
                            accent: Theme.toneFor(card)
                            Accessible.name: modelData.text
                            onClicked: Notifications.invoke(card.notification, modelData.identifier)
                        }
                    }
                }
            }
        }
    }
}
