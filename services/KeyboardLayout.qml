pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

Singleton {
    id: root

    property string layout: "US"
    property string mainKeyboard: ""

    function applyLayoutName(name) {
        const value = (name && name !== "null") ? String(name).trim() : "";
        if (value) root.layout = value.substring(0, 2).toUpperCase();
    }

    function refresh() {
        devicesPoller.running = false;
        devicesPoller.running = true;
    }

    function switchNext() {
        if (root.mainKeyboard)
            Quickshell.execDetached(["hyprctl", "switchxkblayout", "main", "next"]);
    }

    Process {
        id: devicesPoller
        command: ["hyprctl", "devices", "-j"]
        environment: ({ "LC_ALL": "C" })
        running: true

        stdout: StdioCollector {
            onStreamFinished: {
                let keyboards = [];
                try {
                    keyboards = JSON.parse(this.text).keyboards || [];
                } catch (e) {}

                const keyboard = keyboards.find(k => k.main === true) || keyboards[0] || null;
                root.mainKeyboard = keyboard ? String(keyboard.name || "") : "";
                root.applyLayoutName(keyboard ? keyboard.active_keymap : "");
            }
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (!event || event.name !== "activelayout") return;
            const args = event.parse(2);
            if (args.length === 2 && root.mainKeyboard && args[0] === root.mainKeyboard)
                root.applyLayoutName(args[1]);
            else
                root.refresh();
        }
    }
}
