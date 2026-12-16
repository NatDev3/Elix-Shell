import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Services.UPower
import Quickshell.Services.SystemTray
import Quickshell.Networking
import Quickshell.Bluetooth
import "../../services"

PanelWindow {
    id: bar
    anchors { top: true; left: true; right: true }
    implicitHeight: Theme.barHeight
    color: Theme.bg


    Row {
        anchors.left: parent.left
        anchors.leftMargin: Theme.barMargin
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.gap

        Item {
            width: Theme.wsSlot
            height: Theme.wsSlot
            anchors.verticalCenter: parent.verticalCenter

            Text {
                anchors.centerIn: parent
                text: "\u{f303}"
                color: logoMouse.hoverReady ? Theme.accent : Theme.text
                Behavior on color {
                    ColorAnimation { duration: Theme.barHoverDuration; easing.type: Easing.OutCubic }
                }
                font.pixelSize: Theme.sizeTitle
                font.family: Theme.iconFontFamily
            }

            BarHoverArea {
                id: logoMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: { Popouts.toggleLauncher(); }
            }
        }

        Item {
            id: wsRow
            anchors.verticalCenter: parent.verticalCenter

            readonly property int lastId: {
                const ids = Hyprland.workspaces.values.map(w => w.id);
                return ids.length ? Math.max(...ids) : 1;
            }
            readonly property int slotCount: Math.max(Settings.workspacesCount, wsRow.lastId)
            readonly property int activeId: {
                const active = Hyprland.workspaces.values.find(w => w.focused);
                return active?.id ?? 0;
            }

            width: Theme.wsSlot * slotCount + Theme.gapSmall * (slotCount - 1)
            height: Theme.wsSlot

            Rectangle {
                id: activeWorkspacePill
                z: 0
                x: wsRow.activeId > 0
                    ? (wsRow.activeId - 1) * (Theme.wsSlot + Theme.gapSmall) : 0
                width: Theme.wsSlot
                height: Theme.wsSlot
                radius: Theme.radiusCard
                color: Qt.alpha(Theme.accent, Theme.wsActiveOpacity)
                opacity: wsRow.activeId > 0 && wsRow.activeId <= wsRow.slotCount ? 1 : 0

                Behavior on x {
                    NumberAnimation { duration: Theme.wsIndicatorDuration; easing.type: Easing.OutCubic }
                }
                Behavior on opacity {
                    NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                }
            }

            Row {
                id: workspaceSlots
                z: 1
                anchors.fill: parent
                spacing: Theme.gapSmall

                Repeater {
                    model: wsRow.slotCount
                    Item {
                        id: slot
                        required property int index
                        readonly property int wsId: index + 1
                        readonly property var ws: Hyprland.workspaces.values.find(w => w.id === wsId) ?? null
                        readonly property bool active: ws?.focused ?? false
                        readonly property bool occupied: (ws?.toplevels?.values.length ?? 0) > 0
                        readonly property bool hovered: mouse.containsMouse
                        width: Theme.wsSlot
                        height: Theme.wsSlot

                        Rectangle {
                            anchors.fill: parent
                            radius: Theme.radiusCard
                            color: slot.active ? "transparent"
                                : slot.hovered ? Theme.hover
                                : slot.occupied ? Qt.alpha(Theme.text, Theme.wsOccupiedOpacity)
                                : "transparent"

                            Behavior on color {
                                ColorAnimation { duration: 250 }
                            }

                            scale: slot.hovered && !slot.active ? 1.08 : 1.0
                            Behavior on scale {
                                NumberAnimation { duration: 250; easing.type: Easing.OutBack }
                            }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: slot.wsId
                            color: slot.active ? Theme.accent : slot.hovered ? Theme.text : slot.occupied ? Theme.text : Theme.muted
                            font.pixelSize: Theme.sizeBody
                            font.family: Theme.fontFamily
                            font.bold: slot.active

                            Behavior on color {
                                ColorAnimation { duration: 250 }
                            }
                        }

                        BarHoverArea {
                            id: mouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: { Hyprland.dispatch("hl.dsp.focus({ workspace = " + slot.wsId + "})"); }
                        }
                    }
                }
            }

            WheelHandler {
                onWheel: event => {
                    const active = Hyprland.workspaces.values.find(w => w.focused);
                    if (!active) return;
                    const next = Math.max(1, Math.min(wsRow.slotCount, active.id + (event.angleDelta.y < 0 ? 1 : -1)));
                    if (next !== active.id)
                        Hyprland.dispatch("hl.dsp.focus({ workspace = " + next + "})");
                }
            }
        }

        Item {
            id: mediaChip
            width: Players.hasTrack ? mediaRow.implicitWidth : 0
            height: Theme.barHeight
            anchors.verticalCenter: parent.verticalCenter
            clip: true
            opacity: Players.hasTrack ? 1 : 0
            enabled: Players.hasTrack

            readonly property real textMaxWidth: Math.max(0, Math.min(Theme.mediaBarWidth,
                bar.width - Theme.barMargin * 2 - Theme.wsSlot - wsRow.width - clockItem.width - rightRow.width - Theme.gap * 4
                - (Theme.mediaBarCover + Theme.gapSmall * 3 + Theme.gap + Theme.wsSlot * 3 + Theme.gapSmall * 2)))
            readonly property int hoveredControl: {
                if (!chipArea.containsMouse) return -1;
                const x = chipArea.mouseX - controlsRow.x;
                if (x >= previousButton.x && x < previousButton.x + previousButton.width) return 0;
                if (x >= playButton.x && x < playButton.x + playButton.width) return 1;
                if (x >= nextButton.x && x < nextButton.x + nextButton.width) return 2;
                return -1;
            }
            Behavior on width { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }

            BarHoverArea {
                id: chipArea
                anchors.fill: parent
                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    if (mouse.button === Qt.MiddleButton) Players.playPause();
                    else {
                        const x = mouse.x - controlsRow.x;
                        if (x >= previousButton.x && x < previousButton.x + previousButton.width) Players.prevTrack();
                        else if (x >= playButton.x && x < playButton.x + playButton.width) Players.playPause();
                        else if (x >= nextButton.x && x < nextButton.x + nextButton.width) Players.nextTrack();
                        else Popouts.toggleMedia();
                    }
                }
            }

            Row {
                id: mediaRow
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: Theme.gapSmall

                Rectangle {
                    id: mediaCover
                    anchors.verticalCenter: parent.verticalCenter
                    width: Theme.mediaBarCover
                    height: Theme.mediaBarCover
                    radius: Theme.radiusCard
                    color: Theme.card
                    clip: true
                    border.color: Qt.alpha(Theme.text, 0.12)
                    border.width: 1
                    Text {
                        anchors.centerIn: parent
                        text: "\uf001"
                        color: Theme.muted
                        font.pixelSize: Theme.sizeSmall
                        font.family: Theme.iconFontFamily
                    }
                    Image {
                        anchors.fill: parent
                        anchors.margins: 1
                        source: Players.artLocal(Players.artUrl)
                        fillMode: Image.PreserveAspectCrop
                        sourceSize.width: 64
                        sourceSize.height: 64
                        smooth: true
                        mipmap: true
                    }
                }

                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 0
                    width: mediaChip.textMaxWidth

                    Text {
                        id: titleText
                        width: mediaChip.textMaxWidth
                        text: Players.title
                        textFormat: Text.PlainText
                        color: chipArea.hoverReady ? Theme.accent : Theme.text
                        Behavior on color {
                            ColorAnimation { duration: Theme.barHoverDuration; easing.type: Easing.OutCubic }
                        }
                        font.pixelSize: Theme.sizeSmall
                        font.family: Theme.fontFamily
                        font.weight: Font.Bold
                        elide: Text.ElideRight
                    }

                    Text {
                        id: artistText
                        visible: text !== "" && mediaChip.textMaxWidth >= 100
                        width: mediaChip.textMaxWidth
                        text: Players.artist
                        textFormat: Text.PlainText
                        color: Theme.muted
                        font.pixelSize: Theme.sizeTiny
                        font.family: Theme.fontFamily
                        elide: Text.ElideRight
                    }
                }

                Item { width: Theme.gap }

                Row {
                    id: controlsRow
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Theme.gapSmall

                    Item {
                        id: previousButton
                        width: Theme.wsSlot
                        height: Theme.wsSlot
                        Text {
                            id: prevText
                            anchors.centerIn: parent
                            text: "\uf048"
                            color: !Players.canGoPrevious ? Theme.muted : mediaChip.hoveredControl === 0 ? Theme.accent : Theme.text
                            font.pixelSize: Theme.sizeBody
                            font.family: Theme.iconFontFamily
                            scale: mediaChip.hoveredControl === 0 && Players.canGoPrevious ? 1.08 : 1.0
                            Behavior on scale {
                                NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                            }
                            Behavior on color {
                                ColorAnimation { duration: 120; easing.type: Easing.OutCubic }
                            }
                        }
                    }

                    Item {
                        id: playButton
                        width: Theme.wsSlot
                        height: Theme.wsSlot
                        Text {
                            id: playText
                            anchors.centerIn: parent
                            text: Players.isPlaying ? "\uf04c" : "\uf04b"
                            color: Players.canTogglePlaying ? (mediaChip.hoveredControl === 1 ? Theme.accent : Theme.text) : Theme.muted
                            font.pixelSize: Theme.sizeLabel
                            font.family: Theme.iconFontFamily
                            scale: mediaChip.hoveredControl === 1 ? 1.08 : 1.0
                            Behavior on scale {
                                NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                            }
                            Behavior on color {
                                ColorAnimation { duration: 120; easing.type: Easing.OutCubic }
                            }
                        }
                    }

                    Item {
                        id: nextButton
                        width: Theme.wsSlot
                        height: Theme.wsSlot
                        Text {
                            id: nextText
                            anchors.centerIn: parent
                            text: "\uf051"
                            color: !Players.canGoNext ? Theme.muted : mediaChip.hoveredControl === 2 ? Theme.accent : Theme.text
                            font.pixelSize: Theme.sizeBody
                            font.family: Theme.iconFontFamily
                            scale: mediaChip.hoveredControl === 2 && Players.canGoNext ? 1.08 : 1.0
                            Behavior on scale {
                                NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
                            }
                            Behavior on color {
                                ColorAnimation { duration: 120; easing.type: Easing.OutCubic }
                            }
                        }
                    }
                }
            }

        }
    }

    Item {
        id: clockItem
        anchors.centerIn: parent
        width: clockRow.implicitWidth + Theme.gap * 2
        height: Theme.wsSlot

        Row {
            id: clockRow
            anchors.centerIn: parent
            spacing: Theme.gap

            Text {
                text: Qt.formatDateTime(clock.date, "hh:mm")
                color: clockMouse.hoverReady ? Theme.accent : Theme.text
                Behavior on color {
                    ColorAnimation { duration: Theme.barHoverDuration; easing.type: Easing.OutCubic }
                }
                font.pixelSize: Theme.sizeLabel
                font.family: Theme.clockFontFamily
                font.weight: Font.DemiBold
            }

            Text {
                text: Qt.formatDateTime(clock.date, "ddd, dd MMM")
                color: clockMouse.hoverReady ? Theme.accent : Theme.muted
                Behavior on color {
                    ColorAnimation { duration: Theme.barHoverDuration; easing.type: Easing.OutCubic }
                }
                font.pixelSize: Theme.sizeBody
                font.family: Theme.clockFontFamily
            }
        }

        BarHoverArea {
            id: clockMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: { Popouts.toggleCalendar(); }
        }
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }

    Rectangle {
        z: -1
        visible: trayRow.visible
        x: rightRow.x + trayRow.x - Theme.px(4)
        y: (Theme.barHeight - height) / 2
        width: trayRow.width + Theme.px(8)
        height: Theme.barStatusSlot + Theme.px(8)
        radius: Theme.radiusCard
        color: Qt.alpha(Theme.card, 0.25)
    }

    Rectangle {
        z: -1
        x: rightRow.x + connectivityGroup.x - Theme.barStatusGroupPadding
        y: (Theme.barHeight - height) / 2
        width: (batteryItem.visible
            ? systemGroup.x + batteryItem.x + batteryItem.width
            : audioGroup.x + audioGroup.width) - connectivityGroup.x + Theme.barStatusGroupPadding * 2
        height: Theme.barStatusSlot + Theme.barStatusGroupPadding * 2
        radius: Theme.radiusCard
        color: Qt.alpha(Theme.card, 0.25)
    }

    Row {
        id: rightRow
        anchors.right: parent.right
        anchors.rightMargin: Theme.barMargin
        anchors.verticalCenter: parent.verticalCenter
        spacing: Theme.barStatusGroupGap

        Row {
            id: trayRow
            visible: SystemTray.items.values.length > 0
            spacing: Theme.traySpacing
            anchors.verticalCenter: parent.verticalCenter

            Repeater {
                model: SystemTray.items
                delegate: Item {
                    required property var modelData
                    property bool iconFailed: false
                    width: Theme.trayIconSize
                    height: Theme.trayIconSize
                    anchors.verticalCenter: parent.verticalCenter

                    Image {
                        anchors.fill: parent
                        source: modelData.icon
                        sourceSize: Qt.size(Theme.trayIconSize * 2, Theme.trayIconSize * 2)
                        fillMode: Image.PreserveAspectFit
                        mipmap: true
                        visible: !iconFailed
                        scale: trayMouse.containsMouse ? 1.08 : 1.0
                        Behavior on scale {
                            NumberAnimation { duration: 250; easing.type: Easing.OutBack }
                        }
                        onSourceChanged: iconFailed = false
                        onStatusChanged: if (status === Image.Error) iconFailed = true
                    }

                    Text {
                        anchors.centerIn: parent
                        visible: iconFailed
                        text: (modelData.title || modelData.id || "?").charAt(0).toUpperCase()
                        color: Theme.text
                        font.pixelSize: Theme.sizeSmall
                        font.family: Theme.fontFamily
                        scale: trayMouse.containsMouse ? 1.08 : 1.0
                        Behavior on scale {
                            NumberAnimation { duration: 250; easing.type: Easing.OutBack }
                        }
                    }

                    MouseArea {
                        id: trayMouse
                        anchors.fill: parent
                        anchors.margins: Theme.px(-4)
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: mouse => {

                            if (mouse.button === Qt.LeftButton || mouse.button === Qt.RightButton) {
                                if (modelData.menu) {
                                    const point = trayMouse.mapToItem(null, trayMouse.width / 2, trayMouse.height / 2);
                                    TrayPopup.toggle(modelData, point.x, point.y);
                                } else if (mouse.button === Qt.LeftButton && typeof modelData.activate === "function") {
                                    modelData.activate();
                                } else if (typeof modelData.secondaryActivate === "function") {
                                    modelData.secondaryActivate();
                                }
                            } else if (mouse.button === Qt.MiddleButton && typeof modelData.secondaryActivate === "function") {
                                modelData.secondaryActivate();
                            }
                        }
                    }

                    Component.onDestruction: {
                        if (TrayPopup.item === modelData)
                            TrayPopup.close();
                    }

                    WheelHandler {
                        onWheel: {
                            if (!modelData.scroll) return;
                            const horizontal = event.angleDelta.x !== 0;
                            modelData.scroll(horizontal ? event.angleDelta.x : event.angleDelta.y, horizontal);
                        }
                    }
                }
            }
        }

        Item {
            visible: trayRow.visible
            width: Theme.px(18)
            height: 1
        }

        Row {
            id: connectivityGroup
            spacing: Theme.barStatusGroupGap
            anchors.verticalCenter: parent.verticalCenter

            Item {
                id: keyboardItem
                width: keyboardText.implicitWidth + Theme.barStatusModulePadding
                height: Theme.barStatusSlot
                anchors.verticalCenter: parent.verticalCenter

                Text {
                    id: keyboardText
                    anchors.fill: parent
                    text: KeyboardLayout.layout
                    color: keyboardMouse.hoverReady ? Theme.accent : Theme.text
                    Behavior on color {
                        ColorAnimation { duration: Theme.barHoverDuration; easing.type: Easing.OutCubic }
                    }
                    font.pixelSize: Theme.sizeTiny
                    font.family: Theme.fontFamily
                    font.bold: true
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }

                BarHoverArea {
                    id: keyboardMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: KeyboardLayout.switchNext()
                }
            }

            Text {
                id: wifiText
                width: Theme.barStatusSlot + Theme.barStatusModulePadding
                height: Theme.barStatusSlot
                property var wifi: Networking.devices.values.filter(d => d.type === DeviceType.Wifi).find(d => d.connected)
                property var eth: Networking.devices.values.filter(d => d.type === DeviceType.Wired).find(d => d.connected)
                property var connectedNet: wifi?.networks.values.find(n => n.connected)
                readonly property int signalPercent: {
                    if (!connectedNet) return 0;
                    const strength = connectedNet.signalStrength ?? 0;
                    return Math.round(strength <= 1 ? strength * 100 : strength);
                }
                text: eth ? "󰈀" : !Networking.wifiEnabled ? "󰤮"
                    : !wifi ? "󰤯" : signalPercent >= 80 ? "󰤨" : signalPercent >= 60 ? "󰤥"
                    : signalPercent >= 40 ? "󰤢" : signalPercent >= 20 ? "󰤟" : "󰤯"
                color: wifiMouse.hoverReady ? Theme.accent : eth || wifi ? Theme.text : Theme.muted
                Behavior on color {
                    ColorAnimation { duration: Theme.barHoverDuration; easing.type: Easing.OutCubic }
                }
                font.pixelSize: Theme.barStatusIconSize
                font.family: Theme.iconFontFamily
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                anchors.verticalCenter: parent.verticalCenter
                BarHoverArea {
                    id: wifiMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { Popouts.toggleWifi(); }
                }
            }

            Text {
                id: btText
                width: Theme.barStatusSlot + Theme.barStatusModulePadding
                height: Theme.barStatusSlot
                property var adapter: Bluetooth.defaultAdapter
                text: !adapter || !adapter.enabled ? "󰂲" : "󰂯"
                color: btMouse.hoverReady ? Theme.accent : !adapter || !adapter.enabled ? Theme.muted : Theme.text
                Behavior on color {
                    ColorAnimation { duration: Theme.barHoverDuration; easing.type: Easing.OutCubic }
                }
                font.pixelSize: Theme.barStatusIconSize
                font.family: Theme.iconFontFamily
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                anchors.verticalCenter: parent.verticalCenter
                BarHoverArea {
                    id: btMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { Popouts.toggleBluetooth(); }
                }
            }
        }

        Row {
            id: audioGroup
            spacing: Theme.barStatusSpacing
            anchors.verticalCenter: parent.verticalCenter

            Item {
                id: volItem
                property var sink: Pipewire.defaultAudioSink
                property bool muted: sink?.audio?.muted ?? false
                property real volume: sink?.audio?.volume ?? 0
                width: Theme.barStatusSlot + Theme.barStatusModulePadding
                height: Theme.barStatusSlot
                anchors.verticalCenter: parent.verticalCenter

                PwObjectTracker { objects: [volItem.sink] }

                Text {
                    id: volText
                    anchors.fill: parent
                    text: !volItem.sink || volItem.muted || volItem.volume <= 0 ? "󰖁" : volItem.volume > 0.5 ? "󰕾" : "󰖀"
                    color: !volItem.sink ? Theme.muted : volItem.muted ? Theme.danger : volMouse.hoverReady ? Theme.accent : Theme.text
                    Behavior on color {
                        ColorAnimation { duration: Theme.barHoverDuration; easing.type: Easing.OutCubic }
                    }
                    font.pixelSize: Theme.barStatusAudioSize
                    font.family: Theme.iconFontFamily
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }

                BarHoverArea {
                    id: volMouse
                    anchors.fill: parent
                    enabled: volItem.sink !== null
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        
                        if (mouse.button === Qt.RightButton) Audio.toggleMute(Audio.sink);
                        else Popouts.toggleVolume();
                    }
                }

                WheelHandler {
                    onWheel: {
                        if (!volItem.sink) return;
                        const step = event.angleDelta.y > 0 ? 0.05 : -0.05;
                        const v = Math.max(0, Math.min(1, volItem.volume + step));
                        volItem.sink.audio.volume = v;
                        if (volItem.muted && v > 0)
                            volItem.sink.audio.muted = false;
                    }
                }
            }

        }

        Row {
            id: systemGroup
            spacing: Theme.barStatusSpacing
            anchors.verticalCenter: parent.verticalCenter

            Item {
                id: batteryItem
                readonly property bool hasBattery: (UPower.displayDevice?.ready ?? false) && (UPower.displayDevice?.isLaptopBattery ?? false)
                property int pct: Math.max(0, Math.min(100, Math.round((UPower.displayDevice?.percentage ?? 0) * 100)))
                property int previousPct: pct
                readonly property bool charging: UPower.displayDevice?.state === UPowerDeviceState.Charging
                readonly property bool fullyCharged: UPower.displayDevice?.state === UPowerDeviceState.FullyCharged || pct >= 100
                readonly property string glyph: charging ? "󰂄"
                    : pct > 80 ? "󰁹"
                    : pct > 60 ? "󰂀"
                    : pct > 40 ? "󰁾"
                    : pct > 20 ? "󰁼"
                    : "󰂃"
                visible: hasBattery
                width: Theme.barStatusSlot + Theme.barStatusModulePadding
                    + (batMouse.hoverReady ? Theme.gapSmall + batteryPercent.implicitWidth : 0)
                height: Theme.barStatusSlot
                anchors.verticalCenter: parent.verticalCenter
                Behavior on width {
                    NumberAnimation { duration: Theme.barHoverDuration; easing.type: Easing.OutCubic }
                }

                onPctChanged: {
                    if (pct < previousPct)
                        batteryDropAnimation.restart();
                    previousPct = pct;
                }

                SequentialAnimation {
                    id: batteryDropAnimation
                    NumberAnimation { target: batteryIcon; property: "scale"; to: 1.28; duration: 100; easing.type: Easing.OutCubic }
                    NumberAnimation { target: batteryIcon; property: "scale"; to: 1.0; duration: 220; easing.type: Easing.OutCubic }
                }

                Row {
                    id: batteryContent
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: Theme.barStatusModulePadding / 2
                    spacing: Theme.gapSmall

                    Text {
                        id: batteryIcon
                        width: Theme.barStatusSlot
                        height: Theme.barStatusSlot
                        text: batteryItem.glyph
                        color: batteryItem.pct <= 15 ? Theme.danger : batMouse.hoverReady ? Theme.accent : Theme.text
                        Behavior on color {
                            ColorAnimation { duration: Theme.barHoverDuration; easing.type: Easing.OutCubic }
                        }
                        font.pixelSize: Theme.barStatusIconSize
                        font.family: Theme.iconFontFamily
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        scale: 1.0
                    }

                    Text {
                        id: batteryPercent
                        visible: batMouse.hoverReady
                        anchors.verticalCenter: parent.verticalCenter
                        text: batteryItem.fullyCharged ? "100" : batteryItem.pct
                        color: batteryItem.pct <= 15 ? Theme.danger : batMouse.hoverReady ? Theme.accent : Theme.text
                        Behavior on color {
                            ColorAnimation { duration: Theme.barHoverDuration; easing.type: Easing.OutCubic }
                        }
                        font.pixelSize: Theme.sizeBody
                        font.family: Theme.clockFontFamily
                        font.weight: Font.DemiBold
                    }
                }

                BarHoverArea {
                    id: batMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { Popouts.togglePowerProfile(); }
                }
            }

            Item {
                visible: !batteryItem.visible
                width: Theme.px(3)
                height: 1
            }

            Item {
                id: bellItem
                width: Theme.barStatusSlot
                height: Theme.barStatusSlot
                anchors.verticalCenter: parent.verticalCenter

                Text {
                    id: bellText
                    anchors.centerIn: parent
                    text: Notifs.dnd ? "\uf1f6" : "\uf0f3"
                    color: Notifs.dnd ? Theme.muted : bellMouse.hoverReady ? Theme.accent : Theme.text
                    Behavior on color {
                        ColorAnimation { duration: Theme.barHoverDuration; easing.type: Easing.OutCubic }
                    }
                    font.pixelSize: Theme.barStatusIconSize
                    font.family: Theme.iconFontFamily
                }

                Rectangle {
                    visible: Notifs.unread > 0
                    anchors.top: parent.top
                    anchors.left: parent.left
                    anchors.topMargin: Theme.px(1)
                    anchors.leftMargin: Theme.px(-2)
                    width: Theme.px(6)
                    height: width
                    radius: height / 2
                    color: Theme.danger
                    border.width: Theme.px(1)
                    border.color: Theme.bg
                }

                BarHoverArea {
                    id: bellMouse
                    anchors.fill: parent
                    anchors.topMargin: Theme.px(-5)
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        
                        if (mouse.button === Qt.RightButton) Notifs.toggleDnd();
                        else { Popouts.toggleNotifCenter(); Notifs.markRead(); }
                    }
                }
            }

            Text {
                id: powerText
                width: Theme.barStatusSlot
                height: Theme.barStatusSlot
                text: "\uf011"
                color: powerMouse.hoverReady ? Theme.accent : Theme.text
                Behavior on color {
                    ColorAnimation { duration: Theme.barHoverDuration; easing.type: Easing.OutCubic }
                }
                font.pixelSize: Theme.barStatusIconSize
                font.family: Theme.iconFontFamily
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                anchors.verticalCenter: parent.verticalCenter
                BarHoverArea {
                    id: powerMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: { Popouts.togglePower(); }
                }
            }
        }
    }

}
