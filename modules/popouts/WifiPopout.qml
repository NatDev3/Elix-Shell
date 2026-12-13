import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Networking
import "../../services"

Scope {
    id: root
    property var wifi: Networking.devices.values.filter(d => d.type === DeviceType.Wifi).find(d => d.connected)
        ?? Networking.devices.values.filter(d => d.type === DeviceType.Wifi)[0] ?? null
    property var sorted: []
    property var asking: null
    property var connecting: null
    property string connectionError: ""
    property var linkDetails: ({})
    readonly property var connectedNet: root.sorted.find(n => n.connected) ?? null

    onConnectedNetChanged: refreshDetails()

    onWifiChanged: refresh()

    function refresh() {
        const best = {};
        for (const n of root.wifi?.networks.values ?? []) {
            if (!n.name) continue;
            const b = best[n.name];
            if (!b || n.connected || (!b.connected && n.signalStrength > b.signalStrength))
                best[n.name] = n;
        }
        const names = Object.keys(best).sort((x, y) => {
            const a = best[x], b = best[y];
            return (b.connected - a.connected) || (b.known - a.known) || (b.signalStrength - a.signalStrength);
        });
        root.sorted = names.map(n => best[n]);
    }

    function secured(net) {
        return net.security !== WifiSecurityType.Open && net.security !== WifiSecurityType.Owe;
    }

    function connect(net) {
        if (net.connected) return;
        root.connectionError = "";
        root.connecting = net;
        if (net.known || !root.secured(net)) {
            net.connect();
            connectionTimeout.restart();
        } else root.asking = net;
    }

    Timer {
        id: connectionTimeout
        interval: 15000
        onTriggered: {
            if (root.connecting && !root.connecting.connected) {
                root.connectionError = "Could not connect. Check the password or try again.";
                root.connecting = null;
            }
        }
    }

    function refreshDetails() {
        if (!Popouts.wifiOpen || !root.connectedNet || !root.wifi || detailsProc.running) return;
        detailsProc.command = ["sh", "-c", "iw dev \"$1\" link; echo ---; ip -4 -j addr show dev \"$1\"", "sh", root.wifi.name];
        detailsProc.running = true;
    }

    Process {
        id: detailsProc
        stdout: StdioCollector {
            onStreamFinished: {
                const parts = text.split("---");
                const iwText = parts[0] ?? "";
                const ipText = parts[1] ?? "";
                const out = {};
                const bssid = /Connected to ([0-9a-f:]{17})/i.exec(iwText);
                if (bssid) out.bssid = bssid[1].toUpperCase();
                const freq = /freq:\s*([\d.]+)/.exec(iwText);
                if (freq) {
                    const mhz = parseFloat(freq[1]);
                    out.band = mhz >= 5925 ? "6 GHz" : mhz >= 4900 ? "5 GHz" : "2.4 GHz";
                }
                const rate = /tx bitrate:\s*([\d.]+)\s*MBit/i.exec(iwText);
                if (rate) out.speed = rate[1] + " Mbps";
                try {
                    const j = JSON.parse(ipText);
                    out.ip = j[0]?.addr_info?.[0]?.local ?? "";
                } catch (e) {
                    out.ip = "";
                }
                root.linkDetails = out;
            }
        }
    }

    Timer {
        interval: 10000
        running: Popouts.wifiOpen && root.connectedNet !== null
        repeat: true
        onTriggered: root.refreshDetails()
    }

    Component.onCompleted: refresh()

    Connections {
        target: root.wifi?.networks ?? null
        function onValuesChanged() {
            root.refresh();
            if (root.connecting?.connected) {
                connectionTimeout.stop();
                root.connecting = null;
                root.asking = null;
                root.connectionError = "";
            }
        }
    }

    Connections {
        target: root.connecting
        function onConnectedChanged() {
            if (root.connecting?.connected) {
                connectionTimeout.stop();
                root.connecting = null;
                root.asking = null;
                root.connectionError = "";
            }
        }
    }

    PanelWindow {
        visible: panelMotion.active
        screen: Quickshell.screens[0]
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: Popouts.wifiOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"

        AttachedPopoutMotion {
            id: panelMotion
            requested: Popouts.wifiOpen
        }

        onVisibleChanged: {
            if (visible) {
                root.asking = null;
                root.refresh();
                root.refreshDetails();
                if (root.wifi) root.wifi.scannerEnabled = true;
            } else {
                if (root.wifi) root.wifi.scannerEnabled = false;
                connectionTimeout.stop();
                root.connecting = null;
            }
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
                height: Theme.popoutHeight
                y: 0
            }
        }

        AttachedPopoutCorners { parent: popoutSlide; target: wifiCard }

        Rectangle {
            id: wifiCard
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
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: Theme.pad
                height: Theme.popoutHeight - Theme.pad * 2
                spacing: Theme.gap
                transform: Translate { y: panelMotion.contentOffset }

                Item {
                    width: parent.width
                    height: Theme.headerHeight
                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: "Wi-Fi"
                        color: Theme.text
                        font.pixelSize: Theme.sizeTitle
                        font.family: Theme.fontFamily
                        font.bold: true
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: Networking.wifiEnabled ? "On" : "Off"
                        color: Networking.wifiEnabled ? Theme.accent : Theme.muted
                        font.pixelSize: Theme.sizeLabel
                        font.family: Theme.fontFamily
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
                        }
                    }
                }

                Item {
                    id: detailsBox
                    visible: root.connectedNet !== null
                    width: parent.width
                    height: visible ? detailsCol.implicitHeight : 0
                    clip: true

                    Column {
                        id: detailsCol
                        width: parent.width
                        spacing: Theme.gapSmall

                        Text {
                            visible: !!root.linkDetails.ip
                            width: parent.width
                            text: "<font color=\"" + Theme.muted + "\">IP:</font> " + root.linkDetails.ip
                            color: Theme.text
                            font.pixelSize: Theme.sizeBody
                            font.family: Theme.fontFamily
                        }
                        Text {
                            visible: !!root.linkDetails.speed
                            width: parent.width
                            text: "<font color=\"" + Theme.muted + "\">Speed:</font> " + root.linkDetails.speed
                            color: Theme.text
                            font.pixelSize: Theme.sizeBody
                            font.family: Theme.fontFamily
                        }
                        Text {
                            visible: !!root.linkDetails.bssid
                            width: parent.width
                            text: "<font color=\"" + Theme.muted + "\">Access point:</font> " + root.linkDetails.bssid
                            color: Theme.text
                            font.pixelSize: Theme.sizeBody
                            font.family: Theme.fontFamily
                        }
                        Text {
                            visible: !!root.linkDetails.band
                            width: parent.width
                            text: "<font color=\"" + Theme.muted + "\">Band:</font> " + root.linkDetails.band
                            color: Theme.text
                            font.pixelSize: Theme.sizeBody
                            font.family: Theme.fontFamily
                        }
                        Text {
                            visible: (root.wifi?.address ?? "") !== ""
                            width: parent.width
                            text: "<font color=\"" + Theme.muted + "\">MAC:</font> " + (root.wifi?.address ?? "")
                            color: Theme.text
                            font.pixelSize: Theme.sizeBody
                            font.family: Theme.fontFamily
                        }
                    }
                }

                Item {
                    width: parent.width
                    height: parent.height - Theme.headerHeight - detailsBox.height - Theme.gap * (detailsBox.visible ? 2 : 1)

                    ListView {
                        anchors.fill: parent
                        clip: true
                        spacing: Theme.gapSmall
                        model: root.sorted
                        delegate: Item {
                            required property var modelData
                            width: parent.width
                            height: root.asking === modelData
                                ? Theme.rowHeight + Theme.gapSmall + Theme.fieldHeight
                                    + (root.connectionError ? Theme.gapSmall + Theme.sizeTiny + Theme.gapSmall : 0)
                                : Theme.rowHeight

                            Rectangle {
                                width: parent.width
                                height: Theme.rowHeight
                                radius: Theme.radiusCard
                                color: modelData.connected ? Theme.card : rowMouse.containsMouse ? Theme.hover : "transparent"
                                Text {
                                    anchors.left: parent.left
                                    anchors.leftMargin: Theme.gap
                                    anchors.right: parent.right
                                    anchors.rightMargin: modelData.known && !modelData.connected ? Theme.pad + Theme.sizeBody : Theme.gap
                                    anchors.verticalCenter: parent.verticalCenter
                                    elide: Text.ElideRight
                                    text: modelData.name + "  " + Math.round(modelData.signalStrength * 100) + "%"
                                    color: modelData.connected ? Theme.accent : Theme.text
                                    font.pixelSize: Theme.sizeBody
                                    font.family: Theme.fontFamily
                                }
                                MouseArea {
                                    id: rowMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (modelData.connected) modelData.disconnect();
                                        else root.connect(modelData);
                                    }
                                }
                                Text {
                                    visible: modelData.known && !modelData.connected
                                    anchors.right: parent.right
                                    anchors.rightMargin: Theme.gap
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: "\uf00d"
                                    color: Theme.danger
                                    font.pixelSize: Theme.sizeBody
                                    font.family: Theme.iconFontFamily
                                    MouseArea {
                                        anchors.fill: parent
                                        anchors.margins: Theme.px(-6)
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: modelData.forget()
                                    }
                                }
                            }

                            Rectangle {
                                visible: root.asking === modelData
                                y: Theme.rowHeight + Theme.gapSmall
                                width: parent.width
                                height: Theme.fieldHeight
                                radius: Theme.radiusCard
                                color: Theme.card
                                TextInput {
                                    id: field
                                    anchors.fill: parent
                                    anchors.margins: Theme.gapSmall
                                    color: Theme.text
                                    font.pixelSize: Theme.sizeBody
                                    font.family: Theme.fontFamily
                                    echoMode: TextInput.Password
                                    enabled: root.asking === modelData
                                    onEnabledChanged: {
                                        text = "";
                                        if (enabled) forceActiveFocus();
                                    }
                                    onTextChanged: {
                                        if (root.connectionError.startsWith("Could not")) root.connectionError = "";
                                    }
                                    onAccepted: {
                                        if (text.length >= 8) {
                                            modelData.connectWithPsk(text);
                                            root.connecting = modelData;
                                            root.connectionError = "Connecting…";
                                            connectionTimeout.restart();
                                        } else root.connectionError = "Password must be at least 8 characters.";
                                    }
                                    Keys.onEscapePressed: root.asking = null
                                }
                                Text {
                                    anchors.left: parent.left
                                    anchors.leftMargin: Theme.gapSmall
                                    y: Theme.fieldHeight + Theme.gapSmall
                                    visible: root.asking === modelData && root.connectionError !== ""
                                    text: root.connectionError
                                    color: root.connectionError.startsWith("Could not") ? Theme.danger : Theme.muted
                                    font.pixelSize: Theme.sizeTiny
                                    font.family: Theme.fontFamily
                                }
                                Text {
                                    anchors.left: parent.left
                                    anchors.leftMargin: Theme.gapSmall
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: !field.text
                                    text: "Password"
                                    color: Theme.muted
                                    font.pixelSize: Theme.sizeBody
                                    font.family: Theme.fontFamily
                                }
                            }
                        }

                    Text {
                        visible: root.sorted.length === 0
                        anchors.centerIn: parent
                        text: "No networks found"
                        color: Theme.muted
                        font.pixelSize: Theme.sizeBody
                        font.family: Theme.fontFamily
                    }
                }
                }
            }
        }
    }
}
