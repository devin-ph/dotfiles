import QtQuick
import QtQuick.Shapes

// One brush stroke of the annotator, in image pixels: a round-capped polyline at its own opacity.
Shape {
    id: shape
    property var stroke: null
    visible: !!stroke
    opacity: stroke ? stroke.opacity : 1
    preferredRendererType: Shape.CurveRenderer
    ShapePath {
        strokeColor: shape.stroke ? shape.stroke.color : "transparent"
        strokeWidth: shape.stroke ? shape.stroke.width : 1
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        joinStyle: ShapePath.RoundJoin
        PathPolyline { path: shape.stroke ? shape.stroke.points : [] }
    }
}
