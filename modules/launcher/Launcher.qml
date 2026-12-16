import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../services"

Scope {
    id: root
    property string query: ""
    property var apps: DesktopEntries.applications.values.filter(a => !a.noDisplay)
    property var results: apps.filter(a => a.name.toLowerCase().includes(query.toLowerCase()))

    IpcHandler {
        target: "launcher"
        function toggle(): void { Popouts.toggleLauncher(); }
    }

    PanelWindow {
        visible: Popouts.launcherOpen
        screen: Quickshell.screens[0]
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"

        onVisibleChanged: {
            if (visible) {
                root.query = "";
                search.text = "";
                search.forceActiveFocus();
            }
        }

        Rectangle {
            anchors.fill: parent
            color: "black"
            opacity: 0.5
            MouseArea {
                anchors.fill: parent
                onClicked: Popouts.closeAll()
            }
        }

        Rectangle {
            anchors.centerIn: parent
            width: Theme.launcherWidth
            height: Theme.launcherHeight
            radius: Theme.radiusPanel
            color: Theme.bg

            Column {
                anchors.fill: parent
                anchors.margins: Theme.padLarge
                spacing: Theme.gap

                TextInput {
                    id: search
                    width: parent.width
                    color: Theme.text
                    font.pixelSize: Theme.sizeTitle
                    font.family: Theme.fontFamily
                    focus: true
                    onTextChanged: root.query = text
                    Keys.onEscapePressed: Popouts.closeAll()
                    Keys.onReturnPressed: {
                        if (root.results.length > 0 && list.currentIndex >= 0) {
                            root.results[list.currentIndex].execute();
                            Popouts.closeAll();
                        }
                    }
                    Keys.onDownPressed: list.currentIndex = Math.min(list.currentIndex + 1, root.results.length - 1)
                    Keys.onUpPressed: list.currentIndex = Math.max(list.currentIndex - 1, 0)
                }

                ListView {
                    id: list
                    width: parent.width
                    height: parent.height - search.height - Theme.gap
                    clip: true
                    spacing: Theme.gapSmall
                    model: root.results
                    currentIndex: 0
                    onCountChanged: currentIndex = 0
                    delegate: Rectangle {
                        width: ListView.view.width
                        height: Theme.launcherRowHeight
                        radius: Theme.radiusCard
                        color: ListView.isCurrentItem ? Theme.card : "transparent"
                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: Theme.gap
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData.name
                            textFormat: Text.PlainText
                            color: ListView.isCurrentItem ? Theme.accent : Theme.text
                            font.pixelSize: Theme.sizeLabel
                            font.family: Theme.fontFamily
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: {
                                modelData.execute();
                                Popouts.closeAll();
                            }
                        }
                    }
                }
            }
        }
    }
}
