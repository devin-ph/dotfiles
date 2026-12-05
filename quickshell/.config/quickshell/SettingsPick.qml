import QtQuick

// A row on a Settings page whose value is one of a few `choices` ([{key, label, icon?}]): the
// current one's name at its end with a caret; a click opens the choices beneath it (ChoiceList),
// and choosing one closes them.
Column {
    id: root
    property string symbol: ""
    property string title: ""
    property bool divider: true
    property var choices: []
    property string current: ""
    property bool open: false
    signal chosen(string key)
    width: parent ? parent.width : 0
    SettingsRow {
        divider: root.divider
        symbol: root.symbol
        title: root.title
        clickable: true
        selected: root.open
        Accessible.role: Accessible.ComboBox
        onClicked: root.open = !root.open
        UiText {
            anchors.verticalCenter: parent.verticalCenter
            text: (root.choices.find(c => c.key === root.current) || {label: ""}).label
            color: Theme.palette.muted
        }
        SymbolIcon {
            anchors.verticalCenter: parent.verticalCenter
            width: 12; height: 12
            name: root.open ? "local/caret-up" : "local/caret-down"; ink: Theme.palette.muted
        }
    }
    Reveal {
        shown: root.open
        ChoiceList {
            x: 44; width: parent.width - 44 - 10
            bottomPadding: 6
            items: root.choices
            current: root.current
            onChosen: key => { root.open = false; root.chosen(key); }
        }
    }
}
