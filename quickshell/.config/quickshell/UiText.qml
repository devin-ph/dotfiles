import QtQuick

// Text in the UI host's type system. `face` picks the family: ui (Inter), display (Inter
// Display, large figures) or mono (JetBrains Mono, technical readouts). `numeric` asks for mono
// unless a face is given; the display roles (clock, value, hero) default to display.
Text {
    id: root
    textFormat: Text.PlainText
    property string role: "body"
    property bool numeric: false
    property bool strong: false
    property string face: ""
    readonly property string resolvedFace: face.length ? face
        : role === "clock" || role === "value" || role === "hero" ? "display" : numeric ? "mono" : "ui"
    font.family: resolvedFace === "display" ? Theme.displayFont : resolvedFace === "mono" ? Theme.monoFont : Theme.uiFont
    font.pixelSize: (Theme.typeScale[role] || Theme.typeScale.body) - (resolvedFace === "mono" && role !== "value" && role !== "hero" ? 1 : 0)
    font.weight: strong || role === "title" || role === "clock" || role === "hero" ? Font.DemiBold
        : role === "label" || role === "caption" || role === "value" || role === "overline" ? Font.Medium : Font.Normal
    font.capitalization: role === "overline" ? Font.AllUppercase : Font.MixedCase
    font.letterSpacing: role === "overline" ? .7 : resolvedFace === "display" ? -.3 : 0
    // Tabular figures keep changing numbers from shifting; cv11 is Inter's single-storey a.
    font.features: resolvedFace === "mono" ? ({}) : ({"tnum": 1, "cv11": 1})
    color: role === "caption" || role === "supporting" || role === "overline" ? Theme.palette.muted : Theme.palette.text
    Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
}
