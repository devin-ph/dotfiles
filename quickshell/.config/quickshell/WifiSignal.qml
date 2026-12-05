import QtQuick

// A Wi-Fi network's signal as the whole fan, faint, with the arcs its strength reaches drawn over
// it. `strength` 0–1; 0 leaves only the faint fan (a saved network out of range).
Item {
    id: root
    property real strength: 0
    property color ink: Theme.palette.text
    readonly property string level: strength >= .7 ? "wifi-high" : strength >= .45 ? "wifi-medium" : strength >= .2 ? "wifi-low" : "wifi-none"
    SymbolIcon { anchors.fill: parent; name: "local/wifi-high"; ink: Theme.fade(root.ink, .28) }
    SymbolIcon { anchors.fill: parent; visible: root.strength > 0; name: "local/" + root.level; ink: root.ink }
}
