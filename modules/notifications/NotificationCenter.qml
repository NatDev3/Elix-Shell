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

                ListView {
                    width: parent.width
                    height: parent.height - Theme.headerHeight - Theme.gap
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
