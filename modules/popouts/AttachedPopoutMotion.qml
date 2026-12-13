import QtQuick
import "../../services"

Item {
    id: root

    width: 0
    height: 0
    visible: false

    property bool requested: false
    property bool active: false
    property bool animated: true
    property int openDuration: 700
    property int closeDuration: 180
    property real progress: 0
    property real time: 0
    property real origin: 0
    property real contentTravel: Theme.px(6)
    readonly property real attachedProgress: Math.max(0, Math.min(1, progress))
    readonly property real contentOffset: (1 - progress) * contentTravel

    function springValue(t) {
        return 1 - Math.exp(-7 * t) * (Math.cos(5.62 * t) + 1.2456 * Math.sin(5.62 * t));
    }

    Component.onCompleted: {
        if (requested && !active) {
            active = true;
            progress = 1;
        }
    }

    onTimeChanged: if (openAnim.running) progress = origin + (1 - origin) * springValue(time)

    onProgressChanged: {
        if (!requested && active && progress <= 0.001 && !linger.running)
            linger.restart();
    }

    onRequestedChanged: {
        openAnim.stop();
        closeAnim.stop();
        if (requested) {
            linger.stop();
            active = true;
            if (!animated) {
                progress = 1;
                return;
            }
            origin = progress;
            openAnim.restart();
        } else if (!animated || progress <= 0.001) {
            progress = 0;
            linger.restart();
        } else {
            closeAnim.restart();
        }
    }

    property NumberAnimation openAnim: NumberAnimation {
        target: root
        property: "time"
        from: 0
        to: 1
        duration: root.openDuration
        onFinished: root.progress = 1
    }

    property NumberAnimation closeAnim: NumberAnimation {
        target: root
        property: "progress"
        to: 0
        duration: root.closeDuration
        easing.type: Easing.InQuad
    }

    property Timer linger: Timer {
        interval: 60
        onTriggered: {
            if (!root.requested)
                root.active = false;
        }
    }
}
