import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import "../../services"

Scope {
    id: root

    IpcHandler {
        target: "powermenu"
        function toggle(): void { Popouts.togglePower(); }
    }

    PanelWindow {
        visible: Popouts.powerOpen
        screen: Quickshell.screens[0]
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"

        Rectangle {
            anchors.fill: parent
            color: "black"
            opacity: 0.5
            MouseArea {
                anchors.fill: parent
                onClicked: Popouts.closeAll()
            }
        }

        Row {
            anchors.centerIn: parent
            spacing: Theme.powerGap
            PowerButton { label: "Lock"; onClicked: Quickshell.execDetached(["loginctl", "lock-session"]) }
            PowerButton { label: "Suspend"; onClicked: Quickshell.execDetached(["systemctl", "suspend"]) }
            PowerButton { label: "Log out"; onClicked: Hyprland.dispatch("hl.dsp.exit()") }
            PowerButton { label: "Reboot"; onClicked: Quickshell.execDetached(["systemctl", "reboot"]) }
            PowerButton { label: "Shut down"; onClicked: Quickshell.execDetached(["systemctl", "poweroff"]) }
        }

        Item {
            focus: Popouts.powerOpen
            Keys.onEscapePressed: Popouts.closeAll()
        }
    }

    component PowerButton: Rectangle {
        id: btn
        required property string label
        signal clicked
        width: Theme.powerButtonWidth
        height: Theme.powerButtonHeight
        radius: Theme.radiusPanel
        color: btnMouse.containsMouse ? Theme.hover : Theme.card
        Text {
            anchors.centerIn: parent
            text: btn.label
            color: Theme.text
            font.pixelSize: Theme.sizeLabel
            font.family: Theme.fontFamily
        }
        MouseArea {
            id: btnMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: {
                Popouts.closeAll();
                btn.clicked();
            }
        }
    }
}
