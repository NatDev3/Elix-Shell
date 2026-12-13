import QtQuick
import "../../services"
import "media" as Media

Item {
    id: root

    required property Item target
    property real size: Theme.radiusPanel
    property color fillColor: Theme.bg

    x: target.x - size
    y: target.y
    width: target.width + size * 2
    height: size
    z: target.z

    Media.ConcaveCorner {
        x: 0
        y: 0
        size: root.size
        color: root.fillColor
        mirrored: true
    }

    Media.ConcaveCorner {
        x: root.width - width
        y: 0
        size: root.size
        color: root.fillColor
    }
}
