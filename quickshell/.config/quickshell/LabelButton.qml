import QtQuick

// A ControlButton with an icon and a short label beside it, as wide as its label needs
// (the annotator's toolbar). Compact, it shows only the icon and the label as its hint.
ControlButton {
    id: root
    property string label: ""
    property bool compact: false
    text: compact ? "" : label
    hint: compact ? label : ""
    fitValue: true
    valueAlignment: Text.AlignLeft
    TextMetrics { id: metrics; font.family: Theme.uiFont; font.pixelSize: Theme.typeScale.body; font.weight: Font.DemiBold; text: root.text }
    valueWidth: Math.ceil(metrics.width) + 2
    implicitWidth: text.length ? symbolSize + contentGap + valueWidth + padding * 2 + 8 : Theme.controlHeight
}
