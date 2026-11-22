pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// The power overlay's content: a greeting with the uptime, then the session switches.
FocusScope {
    id: root
    property bool showFocus: false
    property string uptime: ""
    implicitWidth: tiles.width
    implicitHeight: column.implicitHeight
    function enter(): void {
        uptimeFile.reload();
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
    function greeting(): string {
        const hour = new Date().getHours();
        return hour < 5 ? "Good night" : hour < 12 ? "Good morning" : hour < 18 ? "Good afternoon" : "Good evening";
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
                text: root.greeting() + ", " + (Quickshell.env("USER") || "there"); role: "value"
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
