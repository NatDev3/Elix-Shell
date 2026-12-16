import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../services"

Scope {
    id: root
    property string tab: "outputs"

    IpcHandler {
        target: "volume"
        function toggle(): void { Popouts.toggleVolume(); }
    }

    // The bar can open the popout on a specific tab (mic pill -> Inputs).
    Connections {
        target: Popouts
        function onVolumeOpenChanged() {
            if (Popouts.volumeOpen) root.tab = Popouts.volumeTab;
        }
    }

    component AudioSliderRow: Item {
        id: row
        required property var node
        property string label: ""

        height: Theme.rowHeight

        property real volume: row.node?.audio?.volume ?? 0
        property bool muted: row.node?.audio?.muted ?? false

        Text {
            id: pctText
            visible: row.label === ""
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            text: Math.round(row.volume * 100) + "%"
            color: row.muted ? Theme.danger : Theme.text
            font.pixelSize: Theme.sizeBody
            font.family: Theme.fontFamily
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Audio.toggleMute(row.node)
            }
        }

        Text {
            id: labelText
            visible: row.label !== ""
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: Theme.audioLabelWidth
            elide: Text.ElideRight
            text: row.label
            color: Theme.text
            font.pixelSize: Theme.sizeBody
            font.family: Theme.fontFamily
        }

        ThemedSlider {
            id: slider
            anchors.left: row.label === "" ? pctText.right : labelText.right
            anchors.leftMargin: Theme.gap
            anchors.right: row.label === "" ? parent.right : muteButton.left
            anchors.rightMargin: Theme.gap
            anchors.verticalCenter: parent.verticalCenter
            from: 0
            to: 1
            onMoved: Audio.setVolume(row.node, value)

            // Follows the real volume when not being dragged, without
            // fighting the drag (a plain value binding breaks on drag).
            Binding {
                target: slider
                property: "value"
                value: row.volume
                when: !slider.pressed
            }
        }

        Text {
            id: muteButton
            visible: row.label !== ""
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            text: row.muted ? "MUTE" : "\uf001"
            color: row.muted ? Theme.danger : Theme.muted
            font.pixelSize: Theme.sizeBody
            font.family: Theme.iconFontFamily
            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Audio.toggleMute(row.node)
            }
        }
    }

    PanelWindow {
        visible: panelMotion.active
        screen: Quickshell.screens[0]
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: Popouts.volumeOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"

        AttachedPopoutMotion {
            id: panelMotion
            requested: Popouts.volumeOpen
        }

        Item {
            anchors.fill: parent
            focus: Popouts.volumeOpen
            Keys.onEscapePressed: Popouts.closeAll()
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

        AttachedPopoutCorners { parent: popoutSlide; target: volumeCard }

        Rectangle {
            id: volumeCard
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
                id: col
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
                        text: "Audio"
                        color: Theme.text
                        font.pixelSize: Theme.sizeTitle
                        font.family: Theme.fontFamily
                        font.bold: true
                    }
                }

                Row {
                    id: tabRow
                    width: parent.width
                    height: Theme.rowHeight
                    spacing: Theme.gapSmall

                    Repeater {
                        id: tabRepeater
                        model: [
                            { id: "outputs", label: "Outputs" },
                            { id: "inputs", label: "Inputs" },
                            { id: "streams", label: "Streams" }
                        ]

                        delegate: Rectangle {
                            required property var modelData
                            width: (tabRow.width - Theme.gapSmall * (tabRepeater.count - 1)) / tabRepeater.count
                            height: Theme.rowHeight
                            radius: Theme.radiusCard
                            color: root.tab === modelData.id ? Theme.accent : (tabMouse.containsMouse ? Theme.hover : Theme.card)
                            Text {
                                anchors.centerIn: parent
                                text: modelData.label
                                color: root.tab === modelData.id ? Theme.bg : Theme.text
                                font.pixelSize: Theme.sizeBody
                                font.family: Theme.fontFamily
                            }
                            MouseArea {
                                id: tabMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.tab = modelData.id
                            }
                        }
                    }
                }

                Item {
                    width: parent.width
                    height: parent.height - Theme.headerHeight - Theme.rowHeight - Theme.gap * 2

                    Item {
                        anchors.fill: parent
                        visible: root.tab === "outputs"
                        Column {
                            anchors.fill: parent
                            spacing: Theme.gap

                            AudioSliderRow {
                                width: parent.width
                                node: Audio.sink
                            }

                            ListView {
                                visible: Audio.sinks.length > 0
                                width: parent.width
                                height: parent.height - Theme.rowHeight - Theme.gap
                                clip: true
                                spacing: Theme.gapSmall
                                model: Audio.sinks
                                delegate: Item {
                                    required property var modelData
                                    width: parent.width
                                    height: Theme.rowHeight
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: Theme.radiusCard
                                        color: modelData === Audio.sink ? Theme.card : sinkMouse.containsMouse ? Theme.hover : "transparent"
                                        Text {
                                            anchors.left: parent.left
                                            anchors.leftMargin: Theme.gap
                                            anchors.right: parent.right
                                            anchors.rightMargin: Theme.gap
                                            anchors.verticalCenter: parent.verticalCenter
                                            elide: Text.ElideRight
                                            text: Audio.nodeName(modelData)
                                            textFormat: Text.PlainText
                                            color: modelData === Audio.sink ? Theme.accent : Theme.text
                                            font.pixelSize: Theme.sizeBody
                                            font.family: Theme.fontFamily
                                        }
                                        MouseArea {
                                            id: sinkMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: Audio.setDefaultSink(modelData)
                                        }
                                    }
                                }
                            }

                            Text {
                                visible: Audio.sinks.length === 0
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                text: "No output devices"
                                color: Theme.muted
                                font.pixelSize: Theme.sizeBody
                                font.family: Theme.fontFamily
                            }
                        }
                    }

                    Item {
                        anchors.fill: parent
                        visible: root.tab === "inputs"
                        Column {
                            anchors.fill: parent
                            spacing: Theme.gap

                            AudioSliderRow {
                                width: parent.width
                                node: Audio.source
                            }

                            ListView {
                                visible: Audio.sources.length > 0
                                width: parent.width
                                height: parent.height - Theme.rowHeight - Theme.gap
                                clip: true
                                spacing: Theme.gapSmall
                                model: Audio.sources
                                delegate: Item {
                                    required property var modelData
                                    width: parent.width
                                    height: Theme.rowHeight
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: Theme.radiusCard
                                        color: modelData === Audio.source ? Theme.card : sourceMouse.containsMouse ? Theme.hover : "transparent"
                                        Text {
                                            anchors.left: parent.left
                                            anchors.leftMargin: Theme.gap
                                            anchors.right: parent.right
                                            anchors.rightMargin: Theme.gap
                                            anchors.verticalCenter: parent.verticalCenter
                                            elide: Text.ElideRight
                                            text: Audio.nodeName(modelData)
                                            textFormat: Text.PlainText
                                            color: modelData === Audio.source ? Theme.accent : Theme.text
                                            font.pixelSize: Theme.sizeBody
                                            font.family: Theme.fontFamily
                                        }
                                        MouseArea {
                                            id: sourceMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: Audio.setDefaultSource(modelData)
                                        }
                                    }
                                }
                            }

                            Text {
                                visible: Audio.sources.length === 0
                                width: parent.width
                                horizontalAlignment: Text.AlignHCenter
                                text: "No microphone found"
                                color: Theme.muted
                                font.pixelSize: Theme.sizeBody
                                font.family: Theme.fontFamily
                            }
                        }
                    }

                    Item {
                        anchors.fill: parent
                        visible: root.tab === "streams"
                        ListView {
                            anchors.fill: parent
                            clip: true
                            spacing: Theme.gapSmall
                            model: Audio.streams
                            delegate: Item {
                                required property var modelData
                                width: parent.width
                                height: Theme.rowHeight
                                AudioSliderRow {
                                    anchors.fill: parent
                                    node: modelData
                                    label: Audio.streamLabel(modelData)
                                }
                            }
                        }
                        Text {
                            visible: Audio.streams.length === 0
                            anchors.centerIn: parent
                            text: "No app playing audio"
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
