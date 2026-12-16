import QtQuick
import Quickshell
import Quickshell.Wayland
import "../../services"

PanelWindow {
    visible: Notifs.popups.length > 0
    screen: Quickshell.screens[0]
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; right: true }
    margins.top: Theme.popoutTop
    margins.right: Theme.popoutRight
    implicitWidth: Theme.toastWidth
    implicitHeight: Math.min(Notifs.popups.length, 5) * (Theme.cardHeight + Theme.gap) - Theme.gap
    color: "transparent"

    ListView {
        anchors.fill: parent
        model: Notifs.popups.slice(0, 5)
        spacing: Theme.gap
        interactive: false
        delegate: Rectangle {
            width: ListView.view.width
            height: Theme.cardHeight
            radius: Theme.radiusPanel
            color: Theme.bg
            Text {
                id: summaryText
                anchors.left: parent.left
                anchors.leftMargin: Theme.pad
                anchors.right: parent.right
                anchors.rightMargin: Theme.pad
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
                anchors.right: parent.right
                anchors.rightMargin: Theme.pad
                anchors.top: summaryText.bottom
                anchors.topMargin: Theme.gapSmall
                text: modelData.body
                textFormat: Text.PlainText
                color: Theme.muted
                font.pixelSize: Theme.sizeSmall
                font.family: Theme.fontFamily
                elide: Text.ElideRight
            }
            MouseArea {
                anchors.fill: parent
                onClicked: modelData.close()
            }
        }
    }
}
