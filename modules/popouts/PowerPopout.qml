import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.UPower
import "../../services"

Scope {
    id: root

    IpcHandler {
        target: "powerprofile"
        function toggle(): void { Popouts.togglePowerProfile(); }
    }

    PanelWindow {
        visible: panelMotion.active
        screen: Quickshell.screens[0]
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: Popouts.powerProfileOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"

        AttachedPopoutMotion {
            id: panelMotion
            requested: Popouts.powerProfileOpen
        }

        onVisibleChanged: {
            if (visible) {
                Power.switchFailed = false;
                if (!Power.daemonRunning) Power.checkDaemon();
            }
        }

        Item {
            anchors.fill: parent
            focus: Popouts.powerProfileOpen
            Keys.onEscapePressed: Popouts.closeAll()
        }

        Rectangle {
            anchors.fill: parent
            color: "transparent"
            MouseArea {
                anchors.fill: parent
                onClicked: Popouts.closeAll()
            }
        }

        Item {
            id: popoutViewport
            anchors.left: parent.left
            anchors.right: parent.right
            y: Theme.barHeight
            height: popoutSlide.height * panelMotion.attachedProgress
            clip: true

            Item {
                id: popoutSlide
                width: parent.width
                height: col.implicitHeight + Theme.pad * 2
                y: 0
            }
        }

        AttachedPopoutCorners { parent: popoutSlide; target: powerCard }

        Rectangle {
            id: powerCard
            parent: popoutSlide
            anchors.right: parent.right
            y: 0
            anchors.rightMargin: Theme.popoutRight + Theme.radiusPanel
            width: Theme.popoutWidth
            height: popoutSlide.height * panelMotion.attachedProgress
            radius: Theme.radiusPanel
            topLeftRadius: 0
            topRightRadius: 0
            color: Theme.bg

            Column {
                id: col
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Theme.pad
                spacing: Theme.gap
                transform: Translate { y: panelMotion.contentOffset }

                Item {
                    width: parent.width
                    height: Theme.headerHeight
                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Power"
                        color: Theme.text
                        font.pixelSize: Theme.sizeTitle
                        font.family: Theme.fontFamily
                        font.bold: true
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: Power.daemonRunning ? Power.profileName : ""
                        color: Theme.accent
                        font.pixelSize: Theme.sizeLabel
                        font.family: Theme.fontFamily
                    }
                }

                Text {
                    visible: !Power.daemonChecked
                    width: parent.width
                    text: "Checking for power-profiles-daemon…"
                    color: Theme.muted
                    font.pixelSize: Theme.sizeBody
                    font.family: Theme.fontFamily
                }

                Text {
                    visible: Power.daemonChecked && !Power.daemonRunning
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: "power-profiles-daemon is not running.\nStart it with:\nsudo systemctl enable --now power-profiles-daemon"
                    color: Theme.muted
                    font.pixelSize: Theme.sizeBody
                    font.family: Theme.fontFamily
                }

                Row {
                    id: segRow
                    visible: Power.daemonRunning
                    width: parent.width
                    height: Theme.rowHeight
                    spacing: Theme.gapSmall

                    Repeater {
                        id: segRepeater
                        model: [
                            { label: "Saver", value: PowerProfile.PowerSaver },
                            { label: "Balanced", value: PowerProfile.Balanced },
                            { label: "Performance", value: PowerProfile.Performance }
                        ].filter(o => o.value !== PowerProfile.Performance || Power.hasPerformance)

                        delegate: Rectangle {
                            required property var modelData
                            width: (segRow.width - Theme.gapSmall * (segRepeater.count - 1)) / segRepeater.count
                            height: Theme.rowHeight
                            radius: Theme.radiusCard
                            color: Power.profile === modelData.value ? Theme.accent : (segMouse.containsMouse ? Theme.hover : Theme.card)
                            Text {
                                anchors.centerIn: parent
                                text: modelData.label
                                color: Power.profile === modelData.value ? Theme.bg : Theme.text
                                font.pixelSize: Theme.sizeBody
                                font.family: Theme.fontFamily
                            }
                            MouseArea {
                                id: segMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Power.setProfile(modelData.value)
                            }
                        }
                    }
                }

                Text {
                    visible: Power.batteryPercent > 0
                    width: parent.width
                    text: "<font color=\"" + Theme.muted + "\">Battery:</font> " + Power.batteryPercent + "%" + (Power.timeText ? " · " + Power.timeText : "")
                    color: Theme.text
                    font.pixelSize: Theme.sizeBody
                    font.family: Theme.fontFamily
                }

                Item {
                    visible: Brightness.available
                    width: parent.width
                    height: Theme.rowHeight
                    Text {
                        id: brightLabel
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Brightness"
                        color: Theme.text
                        font.pixelSize: Theme.sizeBody
                        font.family: Theme.fontFamily
                    }
                    ThemedSlider {
                        id: brightSlider
                        anchors.left: brightLabel.right
                        anchors.leftMargin: Theme.gap
                        anchors.right: brightText.left
                        anchors.rightMargin: Theme.gap
                        anchors.verticalCenter: parent.verticalCenter
                        from: 0
                        to: 100
                        stepSize: 1
                        onMoved: Brightness.set(value)

                        Binding {
                            target: brightSlider
                            property: "value"
                            value: Brightness.value
                            when: !brightSlider.pressed
                        }
                    }
                    Text {
                        id: brightText
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: Brightness.value + "%"
                        color: Theme.muted
                        font.pixelSize: Theme.sizeBody
                        font.family: Theme.fontFamily
                    }
                }

                Text {
                    visible: Power.daemonRunning && Settings.powerShowWatts && Power.watts > 0.1
                    width: parent.width
                    text: "<font color=\"" + Theme.muted + "\"></font> " + Power.watts.toFixed(1) + " W"
                    color: Theme.text
                    font.pixelSize: Theme.sizeBody
                    font.family: Theme.fontFamily
                }

                Text {
                    visible: Power.degradationText !== ""
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: Power.degradationText
                    color: Theme.danger
                    font.pixelSize: Theme.sizeBody
                    font.family: Theme.fontFamily
                }

                Text {
                    visible: Power.switchFailed
                    width: parent.width
                    wrapMode: Text.WordWrap
                    text: "Couldn't switch profile — is power-profiles-daemon running?"
                    color: Theme.danger
                    font.pixelSize: Theme.sizeBody
                    font.family: Theme.fontFamily
                }
            }
        }
    }
}
