import QtQuick
import QtQuick.Effects

// A rounded window onto a blurred copy of what lies behind a glass surface, for a surface the
// compositor cannot blur behind: the capture overlay's layer is opaque, so it blurs its frozen
// frame itself (`backdrop`) and lays a patch of it under its toolbar and label. `area` is the
// patch's place in the backdrop.
Item {
    id: root
    required property Item backdrop
    property real radius: 0
    property rect area
    ShaderEffectSource {
        id: patch
        anchors.fill: parent
        visible: false
        sourceItem: root.backdrop
        sourceRect: root.area
    }
    MultiEffect {
        anchors.fill: parent
        source: patch
        maskEnabled: true
        maskSource: shape
        maskThresholdMin: .5
        maskSpreadAtMin: 1
    }
    Item {
        id: shape
        anchors.fill: parent
        visible: false
        layer.enabled: true
        layer.smooth: true
        Rectangle { anchors.fill: parent; radius: root.radius }
    }
}
