pragma ComponentBehavior: Bound
import QtQuick

// A figure whose digits roll like a mechanical counter: each digit is a column of 0–9 that
// slides to its new value; the other characters stand still. Styled like UiText (role, face,
// strong, numeric, pixelSize).
Row {
    id: root
    property string text: ""
    property string role: "body"
    property string face: ""
    property bool numeric: false
    property bool strong: false
    property int pixelSize: 0
    property color color: Theme.palette.text
    readonly property font shownFont: style.font
    baselineOffset: metrics.ascent
    UiText {
        id: style
        visible: false
        role: root.role; face: root.face; numeric: root.numeric; strong: root.strong
    }
    Binding { target: style; property: "font.pixelSize"; value: root.pixelSize; when: root.pixelSize > 0 }
    FontMetrics { id: metrics; font: root.shownFont }
    TextMetrics { id: zero; font: root.shownFont; text: "0" }
    Accessible.role: Accessible.StaticText
    Accessible.name: text
    Repeater {
        model: root.text.length
        delegate: Item {
            id: cell
            required property int index
            readonly property string glyph: root.text.charAt(index)
            // Blanks inside a figure ("  5%") are empty digit positions.
            readonly property bool digit: /[0-9]/.test(glyph) || (glyph === " " && /[0-9]/.test(root.text))
            readonly property int slot: glyph === " " ? 0 : Number(glyph) + 1
            property bool ready: false
            Component.onCompleted: ready = true
            width: digit ? Math.ceil(zero.advanceWidth) : still.implicitWidth
            height: metrics.height
            clip: digit
            Text {
                id: still
                visible: !cell.digit
                text: cell.glyph; font: root.shownFont; color: root.color
                textFormat: Text.PlainText
            }
            Column {
                visible: cell.digit
                y: -cell.slot * metrics.height
                Behavior on y {
                    enabled: cell.ready
                    NumberAnimation { duration: Theme.motionRoll; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.curveRoll }
                }
                Repeater {
                    model: [" ", "0", "1", "2", "3", "4", "5", "6", "7", "8", "9"]
                    Text {
                        required property string modelData
                        width: cell.width; height: metrics.height
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData; font: root.shownFont; color: root.color
                        textFormat: Text.PlainText
                    }
                }
            }
        }
    }
}
