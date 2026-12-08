import QtQuick

// Text in the UI host's three-role Quiet Botanical type system (DESIGN.md §5.1, ADR-0015):
//   - "ui": Be Vietnam Pro (upright humanist sans for high-frequency working chrome)
//   - "serif" / "editorial": Lora (restrained Regular/Medium serif for calm display moments)
//   - "mono": Maple Mono (organic monospace for numeric readouts, timestamps, file sizes)
// `numeric` asks for mono unless an explicit `face` is given. Bar & dense controls stay strictly upright.
Text {
    id: root
    textFormat: Text.PlainText
    property string role: "body"
    property bool numeric: false
    property bool strong: false
    property string face: ""
    readonly property string resolvedFace: face.length ? face
        : (role === "serif" || role === "editorial") ? "serif"
        : role === "mono" ? "mono"
        : (role === "clock" || role === "value" || role === "hero") ? "display"
        : numeric ? "mono" : "ui"
    readonly property bool isSerif: resolvedFace === "serif" || resolvedFace === "editorial"
    font.family: isSerif ? Theme.serifFont
        : resolvedFace === "display" ? Theme.displayFont
        : resolvedFace === "mono" ? Theme.monoFont
        : Theme.uiFont
    font.pixelSize: (Theme.typeScale[role] || (role === "editorial" ? 17 : role === "serif" ? 16 : Theme.typeScale.body))
        - (resolvedFace === "mono" && role !== "value" && role !== "hero" ? 1 : 0)
    font.weight: isSerif ? (strong ? Font.Medium : Font.Normal)
        : (strong || role === "title" || role === "clock" || role === "hero") ? Font.DemiBold
        : (role === "label" || role === "caption" || role === "value" || role === "overline") ? Font.Medium
        : Font.Normal
    font.capitalization: role === "overline" ? Font.AllUppercase : Font.MixedCase
    font.letterSpacing: role === "overline" ? .7 : isSerif ? -.15 : resolvedFace === "display" ? -.3 : 0
    // Tabular figures keep changing numbers from shifting on sans chrome.
    font.features: (resolvedFace === "mono" || isSerif) ? ({}) : ({"tnum": 1})
    color: role === "caption" || role === "supporting" || role === "overline" ? Theme.palette.muted : Theme.palette.text
    Behavior on color { enabled: !Theme.transitioning; ColorAnimation { duration: Theme.motionFast } }
}
