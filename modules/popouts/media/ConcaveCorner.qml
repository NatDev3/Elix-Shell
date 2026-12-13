import QtQuick
import QtQuick.Shapes

// Concave join used where an attached panel grows out of the bar edge.
Shape {
    id: root

    property real size
    property color color
    property bool mirrored: false
    property bool verticalMirrored: false

    width: size
    height: size
    preferredRendererType: Shape.CurveRenderer

    transform: Scale {
        origin.x: root.width / 2
        origin.y: root.height / 2
        xScale: root.mirrored ? -1 : 1
        yScale: root.verticalMirrored ? -1 : 1
    }

    ShapePath {
        fillColor: root.color
        strokeWidth: -1
        startX: 0
        startY: 0

        PathLine { x: root.size; y: 0 }
        PathArc {
            x: 0
            y: root.size
            radiusX: root.size
            radiusY: root.size
            direction: PathArc.Counterclockwise
        }
        PathLine { x: 0; y: 0 }
    }
}
