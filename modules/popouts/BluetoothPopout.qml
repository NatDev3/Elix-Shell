import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Bluetooth
import "../../services"

Scope {
    id: root

    IpcHandler {
        target: "bluetooth"
        function toggle(): void { Popouts.toggleBluetooth(); }
    }

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool on: adapter?.enabled ?? false
    property var pending: []

    readonly property var devices: {
        if (!on) return [];
        return Bluetooth.devices.values.filter(d => {
            if (!d.name || d.name.replace(/-/g, ":") === d.address) return false;
            return d.paired || d.bonded || (adapter?.discovering ?? false);
        }).sort((a, b) => (b.connected - a.connected) || ((b.paired || b.bonded) - (a.paired || a.bonded)) || a.name.localeCompare(b.name));
    }

    function activate(d) {
        if (!root.adapter) return;
        if (d.connected || d.pairing || d.state !== BluetoothDeviceState.Disconnected)
            return;
        if (d.bonded) {
            d.trusted = true;
            d.connect();
        } else {
            if (!adapter.pairable)
                adapter.pairable = true;
            pending.push(d);
            d.pair();
        }
    }

    property bool scanning: false
    onScanningChanged: if (adapter) adapter.discovering = scanning && on

    Timer {
        id: scanIdle
        interval: 30000
        onTriggered: root.scanning = false
    }

    onOnChanged: {
        if (!on) {
            scanning = false;
        } else if (Popouts.bluetoothOpen) {
            scanning = true;
            scanIdle.restart();
        }
    }

    Connections {
        target: Bluetooth.devices
        function onValuesChanged() {
            root.pending = root.pending.filter(d => Bluetooth.devices.values.includes(d));
        }
    }

    // Incoming pairing (e.g. from a phone): open the popout to answer it.
    Connections {
        target: BtAgent
        function onPromptChanged() {
            if (BtAgent.prompt && !Popouts.bluetoothOpen)
                Popouts.openOnly("bluetooth");
        }
    }

    PanelWindow {
        visible: panelMotion.active
        screen: Quickshell.screens[0]
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: Popouts.bluetoothOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"

        AttachedPopoutMotion {
            id: panelMotion
            requested: Popouts.bluetoothOpen
        }

        onVisibleChanged: {
            if (visible) {
                if (root.on) {
                    root.scanning = true;
                    scanIdle.restart();
                }
            } else {
                root.scanning = false;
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

        AttachedPopoutCorners { parent: popoutSlide; target: bluetoothCard }

        Rectangle {
            id: bluetoothCard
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
                        text: "Bluetooth"
                        color: Theme.text
                        font.pixelSize: Theme.sizeTitle
                        font.family: Theme.fontFamily
                        font.bold: true
                    }
                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        text: root.on ? "On" : "Off"
                        color: root.on ? Theme.accent : Theme.muted
                        font.pixelSize: Theme.sizeLabel
                        font.family: Theme.fontFamily
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: if (root.adapter) root.adapter.enabled = !root.on
                        }
                    }
                }

                Rectangle {
                    visible: BtAgent.prompt !== null
                    width: parent.width
                    height: parent.height - Theme.headerHeight - Theme.gap
                    radius: Theme.radiusCard
                    color: Theme.card

                    Column {
                        anchors.centerIn: parent
                        width: parent.width - Theme.pad * 2
                        spacing: Theme.pad

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: BtAgent.prompt?.device?.name ?? "Bluetooth device"
                            textFormat: Text.PlainText
                            color: Theme.text
                            font.pixelSize: Theme.sizeLabel
                            font.family: Theme.fontFamily
                            font.bold: true
                            elide: Text.ElideRight
                        }

                        Text {
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: BtAgent.prompt?.type === "confirm" ? "Confirm this passkey"
                                : BtAgent.prompt?.type === "display" ? "Type this code on the device"
                                : BtAgent.prompt?.type === "pin" ? "Enter the PIN for this device"
                                : BtAgent.prompt?.type === "passkey" ? "Enter the passkey for this device"
                                : BtAgent.prompt?.type === "authorize" ? "Allow this device to pair?"
                                : BtAgent.prompt?.type === "service" ? "Allow this service?"
                                : ""
                            color: Theme.muted
                            font.pixelSize: Theme.sizeBody
                            font.family: Theme.fontFamily
                            wrapMode: Text.Wrap
                        }

                        Text {
                            visible: BtAgent.prompt?.type === "confirm" || BtAgent.prompt?.type === "display"
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            text: BtAgent.prompt?.passkey ?? ""
                            color: Theme.accent
                            font.pixelSize: Theme.sizeCode
                            font.family: Theme.fontFamily
                            font.bold: true
                        }

                        Rectangle {
                            visible: BtAgent.prompt?.type === "pin" || BtAgent.prompt?.type === "passkey"
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Theme.promptFieldWidth
                            height: Theme.fieldHeight
                            radius: Theme.radiusCard
                            color: Theme.bg
                            onVisibleChanged: if (visible) { promptField.text = ""; promptField.forceActiveFocus(); }
                            TextInput {
                                id: promptField
                                anchors.fill: parent
                                anchors.margins: Theme.gapSmall
                                color: Theme.text
                                font.pixelSize: Theme.sizeLabel
                                font.family: Theme.fontFamily
                                inputMethodHints: BtAgent.prompt?.type === "passkey" ? Qt.ImhDigitsOnly : Qt.ImhNone
                                onAccepted: BtAgent.answerPrompt(true, text)
                                Keys.onEscapePressed: BtAgent.answerPrompt(false)
                            }
                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: Theme.gapSmall
                                anchors.verticalCenter: parent.verticalCenter
                                visible: !promptField.text
                                text: BtAgent.prompt?.type === "passkey" ? "Passkey" : "PIN"
                                color: Theme.muted
                                font.pixelSize: Theme.sizeLabel
                                font.family: Theme.fontFamily
                            }
                        }

                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: Theme.gap
                            PromptButton {
                                primary: true
                                label: BtAgent.prompt?.type === "pin" || BtAgent.prompt?.type === "passkey" ? "Pair"
                                    : BtAgent.prompt?.type === "display" ? "Done" : "Confirm"
                                onClicked: {
                                    if (BtAgent.prompt?.type === "pin" || BtAgent.prompt?.type === "passkey")
                                        BtAgent.answerPrompt(true, promptField.text);
                                    else
                                        BtAgent.answerPrompt(true);
                                }
                            }
                            PromptButton {
                                label: BtAgent.prompt?.type === "display" ? "Cancel" : "Reject"
                                onClicked: BtAgent.answerPrompt(false)
                            }
                        }
                    }
                }

                Text {
                    visible: root.devices.length === 0 && BtAgent.prompt === null
                    width: parent.width
                    horizontalAlignment: Text.AlignHCenter
                    text: !root.adapter ? "No adapter" : !root.on ? "Bluetooth is off" : "Searching…"
                    color: Theme.muted
                    font.pixelSize: Theme.sizeBody
                    font.family: Theme.fontFamily
                }

                ListView {
                    visible: root.devices.length > 0 && BtAgent.prompt === null
                    width: parent.width
                    height: parent.height - Theme.headerHeight - Theme.gap
                    clip: true
                    spacing: Theme.gapSmall
                    model: root.devices
                    delegate: Item {
                        required property var modelData
                        readonly property var dev: modelData
                        readonly property bool busy: dev.pairing || dev.state === BluetoothDeviceState.Connecting
                            || dev.state === BluetoothDeviceState.Disconnecting
                        width: parent.width
                        height: Theme.rowHeight

                        Connections {
                            target: dev
                            function onPairedChanged() {
                                if (!dev.paired || !root.pending.includes(dev))
                                    return;
                                root.pending = root.pending.filter(x => x !== dev);
                                if (BtAgent.prompt?.device === dev)
                                    BtAgent.prompt = null;
                                dev.trusted = true;
                                dev.connect();
                            }
                            function onPairingChanged() {
                                if (dev.pairing || dev.paired || !root.pending.includes(dev))
                                    return;
                                root.pending = root.pending.filter(x => x !== dev);
                                if (BtAgent.prompt?.device === dev)
                                    BtAgent.prompt = null;
                            }
                        }

                        Rectangle {
                            width: parent.width
                            height: Theme.rowHeight
                            radius: Theme.radiusCard
                            color: dev.connected ? Theme.card : rowMouse.containsMouse ? Theme.hover : "transparent"

                            MouseArea {
                                id: rowMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (busy) return;
                                    if (dev.connected) dev.disconnect();
                                    else root.activate(dev);
                                }
                            }

                            Text {
                                anchors.left: parent.left
                                anchors.leftMargin: Theme.gap
                                anchors.right: tailRow.left
                                anchors.rightMargin: Theme.gapSmall
                                anchors.verticalCenter: parent.verticalCenter
                                text: dev.name
                                textFormat: Text.PlainText
                                elide: Text.ElideRight
                                color: dev.connected || dev.bonded ? Theme.text : Theme.muted
                                font.pixelSize: Theme.sizeBody
                                font.family: Theme.fontFamily
                            }

                            Row {
                                id: tailRow
                                anchors.right: parent.right
                                anchors.rightMargin: Theme.gap
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: Theme.gapSmall

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: text !== ""
                                    text: dev.pairing ? "Pairing…"
                                        : dev.state === BluetoothDeviceState.Connecting ? "Connecting…"
                                        : dev.state === BluetoothDeviceState.Disconnecting ? "Disconnecting…"
                                        : dev.connected && dev.batteryAvailable ? "Connected · " + Math.round(dev.battery * 100) + "%"
                                        : dev.connected ? "Connected"
                                        : dev.bonded ? "Paired" : "Available"
                                    color: Theme.muted
                                    font.pixelSize: Theme.sizeSmall
                                    font.family: Theme.fontFamily
                                }

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: dev.bonded && !dev.connected && !busy
                                    text: "\uf00d"
                                    color: Theme.danger
                                    font.pixelSize: Theme.sizeBody
                                    font.family: Theme.iconFontFamily
                                    MouseArea {
                                        anchors.fill: parent
                                        anchors.margins: Theme.px(-6)
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: dev.forget()
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }

        Item {
            focus: Popouts.bluetoothOpen
            Keys.onEscapePressed: Popouts.closeAll()
        }
    }

    component PromptButton: Rectangle {
        id: btn
        required property string label
        property bool primary: false
        signal clicked
        width: Theme.promptButtonWidth
        height: Theme.promptButtonHeight
        radius: Theme.radiusCard
        color: primary ? Theme.accent : (btnMouse.containsMouse ? Theme.hover : Theme.card)
        Text {
            anchors.centerIn: parent
            text: btn.label
            color: primary ? Theme.bg : Theme.text
            font.pixelSize: Theme.sizeLabel
            font.family: Theme.fontFamily
        }
        MouseArea {
            id: btnMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }
}
