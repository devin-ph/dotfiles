pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// The power overlay's content: a farewell with the uptime, then the session switches.
FocusScope {
    id: root
    property bool showFocus: false
    property string uptime: ""
    property string farewell: ""
    implicitWidth: tiles.width
    implicitHeight: column.implicitHeight
    function enter(): void {
        uptimeFile.reload();
        farewell = pickFarewell(new Date());
        for (let i = 0; i < repeater.count; ++i) {
            const tile = repeater.itemAt(i);
            if (tile) tile.rise();
        }
        intro.opacity = 0;
        introFade.restart();
        focusAt();
    }
    // Focus the switch the overlay was opened at (Power.at), shown as focused so Enter can be held
    // on it at once; else the first switch, unmarked until a key is pressed.
    function focusAt(): void {
        const index = Math.max(0, Power.kinds.indexOf(Power.at));
        showFocus = Power.at.length > 0;
        if (repeater.itemAt(index)) repeater.itemAt(index).forceActiveFocus();
    }
    Connections {
        target: Power
        function onAtChanged(): void { if (Power.visible) root.focusAt(); }
    }
    // A goodbye for the hour (a short break or the end of the day), sometimes one for the weekday,
    // picked anew each time the overlay opens.
    function pickFarewell(now: date): string {
        const hour = now.getHours(), day = now.getDay();
        const lines = hour < 5 ? ["Get some sleep, %1", "Sleep well, %1", "Finally calling it a night, %1?", "Don't stay up too late, %1"]
            : hour < 12 ? ["See you in a bit, %1", "Coffee break, %1?", "Heading out, %1?", "Have a good morning, %1"]
            : hour < 18 ? ["Taking a break, %1?", "Back soon, %1?", "Stretch your legs, %1", hour < 14 ? "Off to lunch, %1?" : "Have a good afternoon, %1"]
            : hour < 22 ? ["Calling it a day, %1?", "Have a good evening, %1", "Done for today, %1?", "Enjoy your evening, %1"]
            : ["Good night, %1", "Sleep well, %1", "Calling it a night, %1?", "See you tomorrow, %1"];
        if (day === 5 && hour >= 15) lines.push("Have a great weekend, %1");
        if (day === 0 && hour >= 18) lines.push("Ready for the week, %1?");
        if (day === 6 || (day === 0 && hour < 18)) lines.push("Enjoy the rest of your weekend, %1");
        const name = Quickshell.env("USER") || "";
        const line = lines[Math.floor(Math.random() * lines.length)];
        return name ? line.arg(name.charAt(0).toUpperCase() + name.slice(1))
            : line.replace(", %1", "");
    }
    FileView {
        id: uptimeFile
        path: "/proc/uptime"
        onLoaded: {
            const seconds = Number(text().split(/\s+/)[0]);
            if (!isFinite(seconds)) { root.uptime = ""; return; }
            const minutes = Math.floor(seconds / 60), hours = Math.floor(minutes / 60), days = Math.floor(hours / 24);
            root.uptime = "Up " + (days ? days + " d " : "") + (hours % 24 ? hours % 24 + " h " : "") + minutes % 60 + " min";
        }
    }
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) { Power.close(); event.accepted = true; return; }
        root.showFocus = true;
        const index = Array.from({length: repeater.count}, (_, i) => repeater.itemAt(i)).findIndex(t => t && t.activeFocus);
        if (event.key === Qt.Key_Left || event.key === Qt.Key_Right) {
            const next = Math.max(0, Math.min(repeater.count - 1, (index < 0 ? 0 : index) + (event.key === Qt.Key_Left ? -1 : 1)));
            repeater.itemAt(next).forceActiveFocus();
            event.accepted = true;
        }
    }
    Column {
        id: column
        spacing: 28
        Column {
            id: intro
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 4
            UiText {
                anchors.horizontalCenter: parent.horizontalCenter
                text: root.farewell; role: "value"
            }
            UiText {
                anchors.horizontalCenter: parent.horizontalCenter
                visible: text.length > 0
                text: root.uptime; role: "supporting"
            }
        }
        Row {
            id: tiles
            spacing: 20
            Repeater {
                id: repeater
                model: [
                    {kind: "lock", label: "Lock", symbol: "status/system-lock-screen", hold: false},
                    {kind: "sleep", label: "Sleep", symbol: "local/sleep", hold: false},
                    {kind: "logout", label: "Log out", symbol: "system-log-out", hold: true},
                    {kind: "reboot", label: "Reboot", symbol: "system-reboot", hold: true},
                    {kind: "poweroff", label: "Power off", symbol: "system-shutdown", hold: true}
                ]
                delegate: PowerTile {
                    id: tile
                    required property var modelData
                    required property int index
                    label: modelData.label; symbol: modelData.symbol; hold: modelData.hold
                    tone: modelData.kind === "reboot" || modelData.kind === "poweroff" ? Theme.palette.critical : Theme.palette.tonePower
                    showFocus: root.showFocus
                    enabled: !Power.busy || Power.running === modelData.kind
                    onTriggered: Power.run(modelData.kind)
                    // Tiles rise in one after another.
                    function rise(): void { entrance = 0; riseAnimation.restart(); }
                    SequentialAnimation {
                        id: riseAnimation
                        PauseAnimation { duration: 60 + index * 40 }
                        NumberAnimation { target: tile; property: "entrance"; to: 1; duration: 320; easing.type: Easing.OutQuint }
                    }
                }
            }
        }
        UiText {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(implicitWidth, tiles.width)
            visible: Power.error.length > 0 || Power.busy
            text: Power.busy ? (Power.running === "reboot" ? "Rebooting…" : "Powering off…") : Power.error
            role: "supporting"; color: Power.busy ? Theme.palette.muted : Theme.palette.warning
            wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight
            horizontalAlignment: Text.AlignHCenter
        }
    }
    NumberAnimation { id: introFade; target: intro; property: "opacity"; to: 1; duration: Theme.motionPopup; easing.type: Easing.OutCubic }
}
