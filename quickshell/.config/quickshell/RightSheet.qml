pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets

// The right zone's sheets on one Washi surface: the control centre (from the control cluster)
// and the notification centre (from the bell).
// The control centre's main page pairs split Wi-Fi & Bluetooth ceramic tiles at the top, an
// asymmetric middle deck (Volume + Mic horizontal tactile slider cards beside a vertical ceramic
// brightness column), a rich full-width tactile battery gauge card, and a 3-step recessed ceramic
// performance profile strip. Every sub-panel (Wi-Fi, Bluetooth, Output, Input, Battery) glides
// over the same surface with a single anatomy: ← and its name (plus radio switch where applicable).
PopupSheet {
    id: root
    headed: false
    // The page on show: "" for the control centre's main page, a panel (network, bluetooth,
    // output, input, battery), or "notifications".
    property string page: ""
    // Which of the two right-zone sheets that page belongs to.
    readonly property string sheet: page === "notifications" ? "notifications" : "controlcentre"
    tone: Theme.palette.primary
    // Asked for while the sheet is still closing, it reopens on that page.
    property string reopening: ""
    function show(name: string): void {
        page = name;
        if (shown) return;
        reopening = name; present(); reopening = "";
    }
    function openPanel(name: string): void { show(name); }
    // A panel's ← and Escape lead back to the main page; Escape on any other page closes the sheet.
    function back(): void { page = ""; }
    canGoBack: page !== "" && sheet === "controlcentre"
    onBackRequested: back()
    onVisibleChanged: if (!visible) page = reopening
    onOpened: { Performance.refresh(); Brightness.refresh(); Mixer.readPorts(); }

    sheetBody: Item {
        id: pages
        property Item current: mainPage
        property string currentName: ""
        readonly property real target: current ? current.implicitHeight : 0
        // The surface springs to the new height.
        Spring { id: glass; epsilon: .1 }
        property real from: 0
        implicitHeight: glass.value
        // The window never shrinks while the sheet is open: a popup resized smaller once the
        // surface has settled jerks on screen.
        property real peak: 0
        readonly property real reserveHeight: Math.ceil(Math.max(peak, target) * 1.01)
        onTargetChanged: { from = glass.value; peak = Math.max(peak, from, target); if (ready) glass.to(target, Theme.springs.glide); else glass.jump(target); }
        property bool ready: false
        // Where each right-zone sheet's control sits on the bar, left to right.
        function rank(name: string): int { return name === "notifications" ? 1 : 0; }
        function pageFor(name: string, out: Item): Item {
            if (name === "") return mainPage;
            if (name === "notifications") return notificationsPage;
            const slot = slots.itemAt(out === slots.itemAt(0) ? 1 : 0);
            slot.name = name;
            return slot;
        }
        Component.onCompleted: {
            current = pageFor(root.page, null);
            currentName = root.page;
            current.show();
            glass.jump(target);
            ready = true;
        }
        // The rows the sheet brings in one by one as it opens.
        readonly property var rows: current === mainPage ? Array.from(stack.children) : current.rows
        Connections {
            target: root
            function onPageChanged(): void {
                if (!pages.ready) return;
                const out = pages.current, was = pages.currentName, name = root.page;
                if (was === name) return;
                // Between sheets, from the pressed control's side; within the control centre,
                // a panel deeper from the right and the main page back from the left.
                const direction = pages.rank(name) !== pages.rank(was) ? (pages.rank(name) > pages.rank(was) ? 1 : -1) : name ? 1 : -1;
                const into = pages.pageFor(name, out);
                out.leave(direction);
                into.arrive(direction);
                pages.current = into;
                pages.currentName = name;
                if (into.focusBack) Qt.callLater(() => into.focusBack());
                else Qt.callLater(() => root.focusContent());
            }
        }
        SheetPage {
            id: mainPage
            width: parent.width
            implicitHeight: stack.implicitHeight
            // Each direct child of stack is a staggered reveal row.
            Column {
                id: stack
                width: parent.width
                spacing: 10
                readonly property bool hasBrightness: Brightness.available
                readonly property bool hasBattery: Battery.available
                readonly property bool hasProfiles: Performance.available
                readonly property real tileWidth: (width - spacing) / 2
                readonly property real brightnessWidth: 78

                // Top row: split Wi-Fi and Bluetooth ceramic tiles side by side (50/50).
                Row {
                    spacing: stack.spacing
                    SwitchTile {
                        width: stack.tileWidth
                        keyScope: root.keyScope
                        tone: Theme.palette.toneConnectivity
                        symbol: Connectivity.wifiIcon; title: "Wi-Fi"; detail: Connectivity.wifiDetail
                        on: Connectivity.wifiEnabled; busy: Connectivity.wifiBusy; available: Connectivity.wifiUsable
                        onToggled: Connectivity.setWifi(!Connectivity.wifiEnabled)
                        onOpened: root.openPanel("network")
                    }
                    SwitchTile {
                        width: stack.tileWidth
                        keyScope: root.keyScope
                        tone: Theme.palette.toneConnectivity
                        symbol: Connectivity.bluetoothIcon; title: "Bluetooth"; detail: Connectivity.bluetoothDetail
                        on: Connectivity.bluetoothOn; busy: Connectivity.bluetoothBusy; available: !!Connectivity.adapter
                        fillIcon: true
                        onToggled: Connectivity.setBluetooth(!Connectivity.bluetoothOn)
                        onOpened: root.openPanel("bluetooth")
                    }
                }

                // Middle asymmetric row: Volume & Mic horizontal ceramic sliders beside vertical
                // ceramic brightness column (exact matching height).
                Row {
                    width: stack.width
                    spacing: stack.spacing
                    Column {
                        id: slidersCol
                        width: stack.hasBrightness ? stack.width - stack.brightnessWidth - stack.spacing : stack.width
                        spacing: stack.spacing
                        LevelSlider {
                            id: volume
                            width: parent.width
                            keyScope: root.keyScope
                            readonly property var sink: Mixer.output
                            headerLabel: "Volume"
                            headerDetail: Mixer.deviceName(sink)
                            tone: Theme.palette.toneAudio
                            available: Mixer.available(sink)
                            level: Mixer.volume(sink); muted: Mixer.muted(sink); canMute: true; context: sink
                            symbolFor: value => Mixer.speakerIcon(value, volume.muted)
                            Accessible.name: "Volume · " + Mixer.reading(sink)
                            onHeaderClicked: root.openPanel("output")
                            onMoved: (value, target) => Mixer.setVolume(target, Math.round(value))
                            onMuteToggled: Mixer.toggleMute(sink)
                        }
                        LevelSlider {
                            id: microphone
                            width: parent.width
                            keyScope: root.keyScope
                            readonly property var source: Mixer.microphone
                            headerLabel: "Mic"
                            headerDetail: Mixer.deviceName(source)
                            tone: Theme.palette.toneAudio
                            available: Mixer.available(source)
                            level: Mixer.volume(source); muted: Mixer.micMuted; canMute: true; context: source
                            symbolFor: value => microphone.muted ? "local/microphone-slash" : "local/microphone"
                            Accessible.name: "Microphone · " + (Mixer.micMuted ? "Muted" : Mixer.reading(source))
                            onHeaderClicked: root.openPanel("input")
                            onMoved: (value, target) => Mixer.setVolume(target, Math.round(value))
                            onMuteToggled: Mixer.toggleMicMute()
                        }
                    }

                    // Vertical ceramic brightness column (78 px wide, matching 2 stacked sliders).
                    FocusScope {
                        id: brightnessCol
                        visible: stack.hasBrightness
                        width: stack.brightnessWidth
                        height: slidersCol.implicitHeight
                        activeFocusOnTab: true
                        Keys.forwardTo: root.keyScope ? [root.keyScope] : []
                        Accessible.role: Accessible.Slider
                        Accessible.name: "Brightness · " + Math.round(briDisplay.value) + "%"
                        Accessible.onIncreaseAction: nudge(5)
                        Accessible.onDecreaseAction: nudge(-5)

                        readonly property real percent: Brightness.percent
                        readonly property real ratio: Math.max(0, Math.min(1, (briDisplay.value - 1) / 99))
                        property real wheelDelta: 0

                        Spring { id: briDisplay; epsilon: .05 }
                        Timer { id: briSettle; interval: 700; onTriggered: brightnessCol.follow() }
                        function follow(): void {
                            if (!Brightness.available || briSettle.running) return;
                            if (Math.abs(percent - briDisplay.target) < 1e-6) return;
                            if (Math.abs(percent - briDisplay.value) <= 1.5) briDisplay.jump(percent);
                            else briDisplay.to(percent, Theme.springs.glide);
                        }
                        function setBrightness(value: real): void {
                            const clamped = Math.max(1, Math.min(100, value));
                            briDisplay.to(clamped, Theme.springs.glide);
                            briSettle.restart();
                            Brightness.setPercent(clamped);
                        }
                        function nudge(delta: real): void { setBrightness(Math.round(briDisplay.target) + delta); }
                        onPercentChanged: follow()
                        Component.onCompleted: briDisplay.jump(percent)

                        Keys.onPressed: event => {
                            if (event.key === Qt.Key_Up || event.key === Qt.Key_Right) nudge(5);
                            else if (event.key === Qt.Key_Down || event.key === Qt.Key_Left) nudge(-5);
                            else if (event.key === Qt.Key_Home) setBrightness(1);
                            else if (event.key === Qt.Key_End) setBrightness(100);
                            else { event.accepted = false; return; }
                            event.accepted = true;
                        }

                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.cardRadius
                            color: Theme.palette.card
                            border.width: brightnessCol.activeFocus && brightnessCol.focusReason !== Qt.MouseFocusReason ? Theme.focusWidth : 0
                            border.color: Theme.palette.focus
                        }

                        // Top Phosphor light sun glyph.
                        SymbolIcon {
                            id: sunIcon
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 11
                            width: 16; height: 16
                            name: briDisplay.value < 50 ? "local/sun-dim" : "local/sun"
                            ink: Theme.palette.text
                        }

                        // Recessed vertical ceramic groove + bottom-up accent fill + dewdrop bead.
                        Item {
                            id: vTrackHost
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: 35
                            width: 30
                            height: Math.max(48, parent.height - 35 - 33)
                            readonly property real pad: 3

                            ClippingRectangle {
                                id: vWell
                                anchors.fill: parent
                                radius: width / 2
                                color: Theme.isLight
                                    ? Theme.fade(Theme.palette.text, briPointer.containsMouse ? .13 : .10)
                                    : Theme.fade(Theme.palette.shadow, briPointer.containsMouse ? .42 : .48)
                                border.width: 1
                                border.color: Theme.fade(Theme.palette.text, Theme.isLight ? .08 : .10)
                                Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }

                                // Subtle recessed depth shadow along top/left edges.
                                Rectangle {
                                    anchors.top: parent.top; anchors.left: parent.left; anchors.right: parent.right
                                    height: 6
                                    gradient: Gradient {
                                        GradientStop { position: 0.0; color: Theme.fade(Theme.palette.shadow, Theme.isLight ? .14 : .42) }
                                        GradientStop { position: 1.0; color: "transparent" }
                                    }
                                }

                                // Inner vertical fill rising from bottom to top.
                                Item {
                                    id: vFillSlot
                                    x: vTrackHost.pad; y: vTrackHost.pad
                                    width: Math.max(0, vWell.width - vTrackHost.pad * 2)
                                    height: Math.max(0, vWell.height - vTrackHost.pad * 2)
                                    Rectangle {
                                        id: vFill
                                        readonly property real rawH: vFillSlot.height * brightnessCol.ratio
                                        readonly property real fillH: Math.max(width, Math.min(vFillSlot.height, rawH))
                                        anchors.left: parent.left; anchors.right: parent.right
                                        anchors.bottom: parent.bottom
                                        height: fillH
                                        radius: width / 2
                                        color: Theme.palette.primary
                                        Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionPopup } }

                                        // Horizontal ceramic dewdrop bead near top of the fill.
                                        Rectangle {
                                            anchors.horizontalCenter: parent.horizontalCenter
                                            y: 4
                                            width: Math.max(12, parent.width - 8)
                                            height: briPointer.pressed ? 11 : 10
                                            radius: height / 2
                                            color: Theme.isLight ? Theme.palette.surface : Theme.palette.bright
                                            border.width: 1
                                            border.color: Theme.fade(Theme.palette.primary, .36)
                                            opacity: briPointer.containsMouse || briPointer.pressed ? .98 : .90
                                            Behavior on height { NumberAnimation { duration: Theme.motionFast; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveGlass } }
                                            Rectangle {
                                                z: -1
                                                anchors.centerIn: parent
                                                anchors.verticalCenterOffset: 1
                                                width: parent.width + 3; height: parent.height + 3
                                                radius: height / 2
                                                color: Theme.fade(Theme.palette.shadow, Theme.isLight ? .18 : .34)
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Crisp monospace brightness percentage at the bottom.
                        UiText {
                            anchors.horizontalCenter: parent.horizontalCenter
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 10
                            text: Math.round(briDisplay.value) + "%"
                            role: "supporting"; numeric: true; strong: true
                            color: Theme.palette.text
                        }

                        // Whole-column pointer/scroll target for effortless vertical drag & scroll.
                        MouseArea {
                            id: briPointer
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            function valueFromY(py: real): real {
                                const top = vTrackHost.y + vTrackHost.pad;
                                const span = Math.max(1, vTrackHost.height - vTrackHost.pad * 2);
                                const norm = 1 - Math.max(0, Math.min(1, (py - top) / span));
                                return 1 + norm * 99;
                            }
                            onPressed: mouse => {
                                brightnessCol.forceActiveFocus(Qt.MouseFocusReason);
                                brightnessCol.setBrightness(valueFromY(mouse.y));
                            }
                            onPositionChanged: mouse => {
                                if (pressed) brightnessCol.setBrightness(valueFromY(mouse.y));
                            }
                            onWheel: event => {
                                brightnessCol.wheelDelta += event.angleDelta.y || -event.angleDelta.x;
                                const steps = Math.trunc(brightnessCol.wheelDelta / 120);
                                if (steps) {
                                    brightnessCol.wheelDelta -= steps * 120;
                                    brightnessCol.nudge(steps * 5);
                                }
                                event.accepted = true;
                            }
                        }
                    }
                }

                Rectangle {
                    visible: stack.hasBattery || stack.hasProfiles
                    width: parent.width; height: 1
                    color: Theme.palette.divider
                }

                // Bottom section: full-width rich tactile BatteryCard + full-width 3-step ProfileCard.
                BatteryCard {
                    visible: stack.hasBattery
                    width: stack.width
                    keyScope: root.keyScope
                    onChosen: root.openPanel("battery")
                }
                ProfileCard {
                    visible: stack.hasProfiles
                    width: stack.width
                    keyScope: root.keyScope
                }
            }
        }
        Repeater {
            id: slots
            model: 2
            delegate: SheetPage {
                id: slot
                // The panel this slot draws; it unloads once the slot has left.
                property string name: ""
                readonly property bool radio: name === "network" || name === "bluetooth"
                function focusBack(): void { backButton.forceActiveFocus(); }
                // The panel's row for the sheet's opening: the page itself animates its own opacity.
                readonly property var rows: [column]
                onGone: name = ""
                width: pages.width
                implicitHeight: column.implicitHeight
                Column {
                    id: column
                    width: parent.width
                    spacing: 10
                    RowLayout {
                        width: parent.width; height: Theme.controlHeight; spacing: 6
                        ControlButton {
                            id: backButton
                            Layout.leftMargin: -6
                            Keys.forwardTo: [root.keyScope]
                            symbol: "local/arrow-left"
                            Accessible.name: "Back"
                            onClicked: root.back()
                        }
                        UiText {
                            Layout.fillWidth: true; Layout.minimumWidth: 0
                            text: ({network: "Wi-Fi", bluetooth: "Bluetooth", output: "Output", input: "Input", battery: "Battery"})[slot.name] || ""
                            role: "title"; color: Theme.palette.bright; elide: Text.ElideRight
                        }
                        RefreshButton {
                            visible: slot.radio
                            Layout.rightMargin: 4
                            keyScope: root.keyScope
                            enabled: slot.name === "network" ? Connectivity.wifiEnabled : Connectivity.bluetoothOn
                            busy: slot.name === "network" ? Connectivity.rescanning || Connectivity.scanning && !Connectivity.networks.length
                                : Connectivity.rediscovering
                            Accessible.name: slot.name === "network" ? "Look for networks" : "Look for devices"
                            onClicked: slot.name === "network" ? Connectivity.rescanWifi() : Connectivity.rediscoverBluetooth()
                        }
                        ToggleSwitch {
                            visible: slot.radio
                            Keys.forwardTo: [root.keyScope]
                            accent: Theme.palette.toneConnectivity
                            // Follows the radio, not the click.
                            checkable: false
                            checked: slot.name === "network" ? Connectivity.wifiEnabled : Connectivity.bluetoothOn
                            enabled: slot.name === "network" ? Connectivity.wifiUsable : !!Connectivity.adapter
                            Accessible.name: (slot.name === "network" ? "Wi-Fi" : "Bluetooth") + (checked ? " · on" : " · off")
                            onClicked: slot.name === "network" ? Connectivity.setWifi(!Connectivity.wifiEnabled) : Connectivity.setBluetooth(!Connectivity.bluetoothOn)
                        }
                    }
                    Loader {
                        width: parent.width
                        sourceComponent: ({network: wifiPanel, bluetooth: bluetoothPanel, output: outputPanel, input: inputPanel, battery: batteryPanel})[slot.name] || null
                    }
                }
            }
        }
        // The notification centre's page: its heading with Clear all, then the history.
        SheetPage {
            id: notificationsPage
            width: pages.width
            implicitHeight: notificationHeading.height + Theme.headerGap + notificationCenter.implicitHeight
            readonly property var rows: [notificationHeading, notificationCenter]
            RowLayout {
                id: notificationHeading
                width: parent.width; height: Theme.controlHeight; spacing: Theme.gap
                UiText { text: "Notifications"; role: "title"; color: Theme.palette.bright; Layout.fillWidth: true; Layout.minimumWidth: 0; elide: Text.ElideRight }
                ControlButton {
                    visible: Notifications.count > 0
                    Keys.forwardTo: [root.keyScope]
                    implicitHeight: 26; padding: 4
                    text: "Clear all"; textRole: "supporting"
                    accent: Theme.palette.toneNotifications
                    Accessible.name: "Clear all notifications"
                    onClicked: Notifications.clear("")
                }
            }
            NotificationCenter {
                id: notificationCenter
                y: notificationHeading.height + Theme.headerGap
                width: parent.width
                keyScope: root.keyScope
                onActivated: root.dismiss()
            }
        }
        Component { id: wifiPanel; WifiPanel { keyScope: root.keyScope; onLeave: root.dismiss() } }
        Component { id: bluetoothPanel; BluetoothPanel { keyScope: root.keyScope } }
        Component { id: outputPanel; OutputPanel { keyScope: root.keyScope } }
        Component { id: inputPanel; InputPanel { keyScope: root.keyScope } }
        Component { id: batteryPanel; BatteryPanel { keyScope: root.keyScope } }
    }
}
