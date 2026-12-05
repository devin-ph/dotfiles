import QtQuick

// An address typed into a SettingsDialog, as Windows lays them out: its name above, the field
// below. It takes only what an address holds (digits, a–f, `.`, `:`, `/`). `check(text)` says
// whether a value is right: a wrong one is rimmed in the warning colour once the field is left
// (or Save is tried, `validate()`), and an empty one too when `required`.
Column {
    id: root
    property string label: ""
    property bool required: false
    property var check: null
    property alias text: input.text
    readonly property bool valid: text.trim().length ? !check || check(text.trim()) : !required
    function validate(): bool { input.invalid = !valid; return valid; }
    function set(value: string): void { input.text = value; input.invalid = false; }
    width: parent ? parent.width : 0
    spacing: 6
    UiText { text: root.label; role: "supporting" }
    InputField {
        id: input
        width: parent.width
        mono: true
        maximumLength: 45
        validator: RegularExpressionValidator { regularExpression: /[0-9A-Fa-f:.\/]*/ }
        Accessible.name: root.label
        onEditingFinished: if (text.trim().length) root.validate()
    }
}
