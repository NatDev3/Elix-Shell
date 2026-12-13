pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool available: false
    property int value: 0
    property string helper: Qt.resolvedUrl("../core/target/release/elix-core").toString().replace("file://", "")
    property bool everRan: false

    function set(pct) {
        root.value = Math.max(0, Math.min(100, Math.round(pct)));
        helperProc.write(JSON.stringify({ "set": root.value }) + "\n");
    }

    function handleHelper(line) {
        let msg;
        try {
            msg = JSON.parse(line);
        } catch (e) {
            return;
        }
        if (msg.type === "state") {
            root.everRan = true;
            root.available = msg.backend !== "none" && msg.percent >= 0;
            if (msg.percent >= 0)
                root.value = msg.percent;
            return;
        }
        if (msg.type === "error") {
            console.warn("Brightness:", msg.error);
        }
    }

    Process {
        id: helperProc
        command: [root.helper, "brightness"]
        running: true
        stdinEnabled: true
        onExited: {
            root.available = false;
            if (root.everRan)
                helperRestart.restart();
        }
        stdout: SplitParser {
            onRead: (line) => {
                return root.handleHelper(line);
            }
        }
    }

    Timer {
        id: helperRestart
        interval: 5000
        onTriggered: helperProc.running = true
    }
}
