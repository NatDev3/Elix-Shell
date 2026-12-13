import QtQuick
import QtQuick.Controls
import "../../services"

Slider {
    id: root

    property int trackHeight: Theme.sliderTrack
    property int handleSize: Theme.sliderHandle
    property color trackColor: Theme.card
    property color fillColor: Theme.accent
    property color handleColor: Theme.text
    property color handleBorderColor: Theme.accent

    background: Rectangle {
        x: root.leftPadding
        y: root.topPadding + root.availableHeight / 2 - height / 2
        implicitWidth: 200
        implicitHeight: root.trackHeight
        width: root.availableWidth
        height: implicitHeight
        radius: height / 2
        color: root.trackColor

        Rectangle {
            width: root.visualPosition * parent.width
            height: parent.height
            radius: parent.radius
            color: root.enabled ? root.fillColor : Theme.muted
        }
    }

    handle: Rectangle {
        x: root.leftPadding + root.visualPosition * (root.availableWidth - width)
        y: root.topPadding + root.availableHeight / 2 - height / 2
        implicitWidth: root.handleSize
        implicitHeight: root.handleSize
        radius: width / 2
        color: root.enabled ? root.handleColor : Theme.muted
        border.width: root.hovered && root.enabled ? Theme.px(1) : 0
        border.color: root.handleBorderColor
    }
}
