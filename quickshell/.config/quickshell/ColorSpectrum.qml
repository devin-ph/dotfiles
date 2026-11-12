pragma ComponentBehavior: Bound
import QtQuick

// The annotator's colour picker: a spectrum (hue across, white at the top through the full colour
// to black at the bottom), a grey strip under it, and a hex field. Click or drag on either to
// pick; the ring marks the current colour where it lies on them.
Item {
    id: root
    property color current: "#ef4444"
    signal picked(color value)
    // A drag on the spectrum or the greys: began and ended, so it counts as one choice.
    signal dragStarted()
    signal dragEnded()
    readonly property int pane: 296
    implicitWidth: pane
    implicitHeight: column.implicitHeight
    // Spectrum colours are HSL at full saturation: lightness 1 → 0 down the pane, which is exactly
    // the white and black washes over the hue gradient.
    function spectrumAt(x: real, y: real): color {
        const h = Math.max(0, Math.min(1, x / spectrum.width)), t = Math.max(0, Math.min(1, y / spectrum.height));
        return Qt.hsla(h >= 1 ? 0 : h, 1, 1 - t, 1);
    }
    function greyAt(x: real): color { const v = Math.max(0, Math.min(1, x / greys.width)); return Qt.rgba(v, v, v, 1); }
    readonly property bool onGreys: current.hslSaturation < .02
    readonly property bool onSpectrum: !onGreys && current.hslSaturation > .97

    Column {
        id: column
        spacing: 8
        Item {
            id: spectrum
            width: root.pane; height: 150
            Rectangle {
                anchors.fill: parent
                radius: 6
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "#ff0000" }
                    GradientStop { position: 1 / 6; color: "#ffff00" }
                    GradientStop { position: 2 / 6; color: "#00ff00" }
                    GradientStop { position: 3 / 6; color: "#00ffff" }
                    GradientStop { position: 4 / 6; color: "#0000ff" }
                    GradientStop { position: 5 / 6; color: "#ff00ff" }
                    GradientStop { position: 1; color: "#ff0000" }
                }
            }
            Rectangle {
                anchors.fill: parent
                radius: 6
                border.width: 1
                border.color: Theme.palette.edge
                gradient: Gradient {
                    GradientStop { position: 0; color: "#ffffffff" }
                    GradientStop { position: .5; color: "#00ffffff" }
                    GradientStop { position: .5; color: "#00000000" }
                    GradientStop { position: 1; color: "#ff000000" }
                }
            }
            Ring {
                visible: root.onSpectrum
                x: root.current.hslHue * spectrum.width - width / 2
                y: (1 - root.current.hslLightness) * spectrum.height - height / 2
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.CrossCursor
                preventStealing: true
                onPressed: mouse => { root.dragStarted(); root.picked(root.spectrumAt(mouse.x, mouse.y)); }
                onReleased: root.dragEnded()
                onPositionChanged: mouse => { if (pressed) root.picked(root.spectrumAt(mouse.x, mouse.y)); }
            }
        }
        Item {
            id: greys
            width: root.pane; height: 16
            Rectangle {
                anchors.fill: parent
                radius: 5
                border.width: 1
                border.color: Theme.palette.edge
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: "#000000" }
                    GradientStop { position: 1; color: "#ffffff" }
                }
            }
            Ring {
                visible: root.onGreys
                x: root.current.hslLightness * greys.width - width / 2
                y: greys.height / 2 - height / 2
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.CrossCursor
                preventStealing: true
                onPressed: mouse => { root.dragStarted(); root.picked(root.greyAt(mouse.x)); }
                onReleased: root.dragEnded()
                onPositionChanged: mouse => { if (pressed) root.picked(root.greyAt(mouse.x)); }
            }
        }
        Row {
            spacing: 8
            Rectangle {
                width: 30; height: 30; radius: 15
                color: root.current
                border.width: 1
                border.color: Theme.palette.edge
            }
            Rectangle {
                width: root.pane - 38; height: 30
                radius: Theme.controlRadius
                color: Theme.palette.card
                border.width: hex.activeFocus ? 1.5 : 1
                border.color: hex.activeFocus ? Theme.palette.focus : Theme.palette.edge
                UiText {
                    id: hash
                    anchors.verticalCenter: parent.verticalCenter
                    x: 10
                    text: "#"; role: "label"; numeric: true; color: Theme.palette.muted
                }
                TextInput {
                    id: hex
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.left: hash.right; anchors.leftMargin: 2; anchors.right: parent.right; anchors.rightMargin: 10
                    font.family: Theme.monoFont
                    font.pixelSize: Theme.typeScale.label
                    color: Theme.palette.text
                    selectionColor: Theme.palette.selectionFill
                    selectedTextColor: Theme.palette.onSelection
                    maximumLength: 6
                    validator: RegularExpressionValidator { regularExpression: /[0-9a-fA-F]{0,6}/ }
                    // Follows the colour unless it is being typed.
                    Binding on text { value: String(root.current).slice(1, 7).toUpperCase(); when: !hex.activeFocus }
                    onTextEdited: if (text.length === 6) root.picked("#" + text)
                    Keys.onEscapePressed: event => { hex.focus = false; event.accepted = false; }
                }
            }
        }
    }
    component Ring: Rectangle {
        width: 14; height: 14; radius: 7
        color: "transparent"
        border.width: 2
        border.color: "white"
        Rectangle { anchors.fill: parent; anchors.margins: -1; radius: width / 2; color: "transparent"; border.width: 1; border.color: Qt.rgba(0, 0, 0, .55) }
    }
}
