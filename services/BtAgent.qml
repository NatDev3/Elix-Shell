pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io

// Adapted from shiori-shell's bt_agent.py (same JSON protocol).
Singleton {
    id: root

    // Open request of the agent: { type, id, device (object), passkey, entered } or null.
    // type is one of: confirm, authorize, service, pin, passkey, display.
    property var prompt: null
    property bool agentReady: false

    function deviceByPath(path) {
        for (const d of Bluetooth.devices.values) {
            if (d.dbusPath === path)
                return d;
        }
        return null;
    }

    function answerPrompt(ok, value) {
        const p = prompt;
        prompt = null;
        if (!p)
            return;
        if (p.type === "display") {
            // Display requests have no answer; cancel = cancel the pairing.
            if (!ok && p.device)
                p.device.cancelPair();
            return;
        }
        agentProc.write((ok ? "ok " : "no ") + p.id + (ok && value ? " " + value : "") + "\n");
    }

    function handleAgent(line) {
        let msg;
        try {
            msg = JSON.parse(line);
        } catch (e) {
            return;
        }
        if (msg.type === "ready") {
            agentReady = true;
            return;
        }
        if (msg.type === "error") {
            agentReady = false;
            console.warn("BtAgent:", msg.error);
            return;
        }
        if (msg.type === "cancel") {
            prompt = null;
            return;
        }
        // A request is already waiting; the new one replaces it
        // (BlueZ never asks in parallel).
        prompt = {
            "type": msg.type,
            "id": msg.id || 0,
            "device": deviceByPath(msg.device),
            "passkey": msg.passkey || "",
            "entered": msg.entered || 0
        };
    }

    Process {
        id: agentProc

        command: ["python3", Qt.resolvedUrl("../scripts/bt_agent.py").toString().replace("file://", "")]
        running: true
        stdinEnabled: true
        onExited: {
            root.agentReady = false;
            agentRestart.restart();
        }

        stdout: SplitParser {
            onRead: (line) => {
                return root.handleAgent(line);
            }
        }
    }

    Timer {
        id: agentRestart

        interval: 5000
        onTriggered: agentProc.running = true
    }
}
