import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../services"

Scope {
    id: root

    IpcHandler {
        target: "notifcenter"
        function toggle(): void { Popouts.toggleNotifCenter(); }
    }

    PanelWindow {
        visible: Popouts.notifCenterOpen
        screen: Quickshell.screens[0]
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; right: true }
        implicitWidth: Theme.centerWindowWidth
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            color: "black"
            opacity: 0.3
            MouseArea {
                anchors.fill: parent
                onClicked: Popouts.closeAll()
            }
        }

        Rectangle {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            width: Theme.centerWidth
            color: Theme.bg

            Column {
                anchors.fill: parent
                anchors.margins: Theme.pad
                spacing: Theme.gap

                Item {
                    width: parent.width
                    height: Theme.headerHeight
                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Notifications"
                        color: Theme.text
                        font.pixelSize: Theme.sizeTitle
                        font.family: Theme.fontFamily
                        font.bold: true
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Clear all"
                        color: Theme.accent
                        font.pixelSize: Theme.sizeBody
                        font.family: Theme.fontFamily
                        MouseArea {
                            anchors.fill: parent
                            onClicked: Notifs.clear()
                        }
                    }
                }

                Rectangle {
                    id: airplaneCard
                    width: parent.width
                    height: Theme.rowHeight
                    radius: Theme.radiusPanel
                    color: airplaneMouse.containsMouse ? Theme.hover : Theme.card
                    border.width: Radios.airplaneMode ? Theme.borderWidth : 0
                    border.color: Theme.accent

                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.pad
                        anchors.rightMargin: Theme.pad
                        spacing: Theme.gap

                        Text {
                            text: "󰀝"
                            width: Theme.barStatusSlot
                            anchors.verticalCenter: parent.verticalCenter
                            color: Radios.airplaneMode ? Theme.accent : Theme.text
                            font.pixelSize: Theme.barStatusIconSize
                            font.family: Theme.iconFontFamily
                            horizontalAlignment: Text.AlignHCenter
                        }

                        Column {
                            anchors.verticalCenter: parent.verticalCenter
                            width: parent.width - Theme.barStatusSlot - Theme.wifiToggleTrackWidth - Theme.gap * 2
                            Text {
                                text: "Airplane mode"
                                color: Theme.text
                                font.pixelSize: Theme.sizeBody
                                font.family: Theme.fontFamily
                                font.bold: true
                            }
                            Text {
                                text: "Wi-Fi and Bluetooth"
                                color: Theme.muted
                                font.pixelSize: Theme.sizeTiny
                                font.family: Theme.fontFamily
                            }
                        }

                        Rectangle {
                            width: Theme.wifiToggleTrackWidth
                            height: Theme.wifiToggleTrackHeight
                            radius: height / 2
                            anchors.verticalCenter: parent.verticalCenter
                            color: Radios.airplaneMode ? Theme.accent : Theme.wifiToggleOff
                            Rectangle {
                                width: Theme.wifiToggleThumbSize
                                height: width
                                radius: width / 2
                                anchors.verticalCenter: parent.verticalCenter
                                x: Radios.airplaneMode ? parent.width - width - Theme.wifiToggleInset : Theme.wifiToggleInset
                                color: Theme.bg
                            }
                        }
                    }

                    MouseArea {
                        id: airplaneMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Radios.toggleAirplaneMode()
                    }
                }

                ListView {
                    width: parent.width
                    height: parent.height - Theme.headerHeight - airplaneCard.height - Theme.gap * 2
                    clip: true
                    spacing: Theme.gap
                    model: Notifs.list
                    delegate: Rectangle {
                        width: ListView.view.width
                        height: Theme.cardHeight
                        radius: Theme.radiusPanel
                        color: Theme.card
                        Text {
                            id: summaryText
                            anchors.left: parent.left
                            anchors.leftMargin: Theme.pad
                            anchors.right: closeText.left
                            anchors.rightMargin: Theme.gapSmall
                            anchors.top: parent.top
                            anchors.topMargin: Theme.gapSmall
                            text: modelData.summary
                            textFormat: Text.PlainText
                            color: Theme.text
                            font.pixelSize: Theme.sizeLabel
                            font.family: Theme.fontFamily
                            font.bold: true
                            elide: Text.ElideRight
                        }
                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: Theme.pad
                            anchors.right: closeText.left
                            anchors.rightMargin: Theme.gapSmall
                            anchors.top: summaryText.bottom
                            anchors.topMargin: Theme.gapSmall
                            text: modelData.body
                            textFormat: Text.PlainText
                            color: Theme.muted
                            font.pixelSize: Theme.sizeSmall
                            font.family: Theme.fontFamily
                            elide: Text.ElideRight
                        }
                        Text {
                            id: closeText
                            anchors.right: parent.right
                            anchors.rightMargin: Theme.gap
                            anchors.top: parent.top
                            anchors.topMargin: Theme.gapSmall
                            text: "✕"
                            color: Theme.muted
                            font.pixelSize: Theme.sizeLabel
                            font.family: Theme.fontFamily
                            MouseArea {
                                anchors.fill: parent
                                onClicked: modelData.close()
                            }
                        }
                    }
                }
            }
        }

        Item {
            focus: Popouts.notifCenterOpen
            Keys.onEscapePressed: Popouts.closeAll()
        }
    }
}
