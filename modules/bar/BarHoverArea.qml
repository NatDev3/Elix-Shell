import QtQuick
import "../../services"

MouseArea {
    id: root

    property bool hoverReady: false
    hoverEnabled: true

    Timer {
        id: hoverDelay
        interval: Theme.barHoverDelay
        onTriggered: root.hoverReady = true
    }

    Timer {
        id: hoverExitDelay
        interval: Theme.barHoverExitDelay
        onTriggered: root.hoverReady = false
    }

    onEntered: {
        hoverExitDelay.stop();
        hoverDelay.restart();
    }
    onExited: {
        hoverDelay.stop();
        if (hoverReady)
            hoverExitDelay.restart();
    }
}
