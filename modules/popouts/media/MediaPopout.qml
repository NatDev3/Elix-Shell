import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets
import QtQuick.Effects
import QtQuick.Layouts
import "../../../services"
import ".."


Scope {
    id: root

    readonly property int lastWsId: {
        const ids = Hyprland.workspaces.values.map(w => w.id);
        return ids.length ? Math.max(...ids) : 1;
    }
    readonly property int chipX: Theme.barMargin + Theme.wsSlot + Theme.gap
        + Math.max(Settings.workspacesCount, lastWsId) * Theme.wsSlot
        + (Math.max(Settings.workspacesCount, lastWsId) - 1) * Theme.gapSmall
        + Theme.gap

    readonly property bool hasArt: Players.artLocal(Players.artUrl) !== ""
    readonly property real progress: Players.length > 0
        ? Math.min(0.999, Math.max(0, Players.position / Players.length)) : 0

    property bool scrubbing: false
    property real scrubFrac: 0
    property real scrubTurn: 0
    property bool seekHeld: false
    readonly property real shownProgress: scrubbing || seekHeld ? scrubFrac : progress

    property bool manualPlayerSwitch: false

    property real introCover: 0
    property real introText: 0
    property real introControls: 0

    AttachedPopoutMotion {
        id: panelMotion
        requested: Popouts.mediaOpen
        contentTravel: Theme.px(6)
    }

    ParallelAnimation {
        id: introAnim
        running: false

        SequentialAnimation {
            PauseAnimation { duration: 25 }
            NumberAnimation { target: root; property: "introCover"; from: 0; to: 1.0; duration: 380; easing.type: Easing.OutCubic }
        }
        SequentialAnimation {
            PauseAnimation { duration: 55 }
            NumberAnimation { target: root; property: "introText"; from: 0; to: 1.0; duration: 355; easing.type: Easing.OutCubic }
        }
        SequentialAnimation {
            PauseAnimation { duration: 85 }
            NumberAnimation { target: root; property: "introControls"; from: 0; to: 1.0; duration: 325; easing.type: Easing.OutCubic }
        }
    }

    Connections {
        target: Popouts
        function onMediaOpenChanged() {
            if (Popouts.mediaOpen) {
                root.introCover = 0;
                root.introText = 0;
                root.introControls = 0;
                glideAnim.stop();
                playerSwitchAnim.stop();
                root.manualPlayerSwitch = false;
                glideShift.x = 0;
                contentRow.opacity = 1;
                introAnim.restart();
            }
        }
    }

    Timer {
        id: seekHoldTimer
        interval: 700
        onTriggered: root.seekHeld = false
    }

    SequentialAnimation {
        id: glideAnim
        PropertyAction { target: glideShift; property: "x"; value: Theme.px(18) }
        PropertyAction { target: contentRow; property: "opacity"; value: 0 }
        ParallelAnimation {
            NumberAnimation { target: glideShift; property: "x"; to: 0; duration: 360; easing.type: Easing.OutCubic }
            NumberAnimation { target: contentRow; property: "opacity"; to: 1; duration: 300; easing.type: Easing.OutCubic }
        }
    }

    SequentialAnimation {
        id: playerSwitchAnim
        onStarted: root.manualPlayerSwitch = true
        onFinished: root.manualPlayerSwitch = false

        ParallelAnimation {
            NumberAnimation { target: glideShift; property: "x"; to: Theme.px(-18); duration: 200; easing.type: Easing.InCubic }
            NumberAnimation { target: contentRow; property: "opacity"; to: 0; duration: 200; easing.type: Easing.InCubic }
        }
        ScriptAction { script: Players.cycle(); }
        PropertyAction { target: glideShift; property: "x"; value: Theme.px(18) }
        ParallelAnimation {
            NumberAnimation { target: glideShift; property: "x"; to: 0; duration: 390; easing.type: Easing.OutCubic }
            NumberAnimation { target: contentRow; property: "opacity"; to: 1; duration: 340; easing.type: Easing.OutCubic }
        }
    }

    function cyclePlayer() {
        if (!Popouts.mediaOpen || !Players.hasTrack) {
            Players.cycle();
            return;
        }
        playerSwitchAnim.restart();
    }

    Connections {
        target: Players
        function onIdentityChanged() {
            if (Popouts.mediaOpen && Players.hasTrack && !root.manualPlayerSwitch)
                glideAnim.restart();
        }
    }

    IpcHandler {
        target: "media"
        function toggle(): void { Popouts.toggleMedia(); }
    }

    PanelWindow {
        visible: panelMotion.active
        screen: Quickshell.screens[0]
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: Popouts.mediaOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"

        onVisibleChanged: {
            if (!visible) {
                introAnim.stop();
                root.introCover = 0; root.introText = 0; root.introControls = 0;
                root.scrubbing = false; root.seekHeld = false; root.scrubTurn = 0; diskArea.hoverFrac = -1;
            }
        }

        Item {
            anchors.fill: parent
            focus: Popouts.mediaOpen
            Keys.onEscapePressed: Popouts.closeAll()
        }

        Rectangle {
            anchors.fill: parent
            color: "transparent"
            MouseArea {
                anchors.fill: parent
                enabled: Popouts.mediaOpen
                onClicked: Popouts.closeAll()
            }
        }

        Item {
            id: mediaViewport
            readonly property real joinSize: Theme.radiusPanel
            readonly property real frameWidth: Theme.mediaPopoutWidth + Theme.mediaPopoutFrameInset * 2
            readonly property real fullHeight: (Players.hasTrack ? contentCol.implicitHeight + Theme.pad * 2 : emptyText.implicitHeight + Theme.pad * 2)
                + Theme.mediaPopoutFrameInset * 2
            x: root.chipX - joinSize
            y: Theme.barHeight
            width: frameWidth + joinSize * 2
            height: mediaSlide.height * panelMotion.attachedProgress
            clip: true

            Item {
                id: mediaSlide
                width: parent.width
                height: mediaViewport.fullHeight
                y: 0
            }
        }

        Rectangle {
            parent: mediaSlide
            x: mediaViewport.joinSize
            y: 0
            width: mediaViewport.frameWidth
            height: mediaSlide.height * panelMotion.attachedProgress
            color: Theme.bg
            topLeftRadius: 0
            topRightRadius: 0
            bottomLeftRadius: Theme.radiusPanel + Theme.mediaPopoutFrameInset
            bottomRightRadius: Theme.radiusPanel + Theme.mediaPopoutFrameInset
        }

        ConcaveCorner {
            parent: mediaSlide
            x: 0
            y: 0
            size: mediaViewport.joinSize
            color: Theme.bg
            mirrored: true
        }

        ConcaveCorner {
            parent: mediaSlide
            x: mediaViewport.joinSize + mediaViewport.frameWidth
            y: 0
            size: mediaViewport.joinSize
            color: Theme.bg
        }

        ClippingRectangle {
            id: mediaSurface
            parent: mediaSlide
            z: 1
            x: mediaViewport.joinSize + Theme.mediaPopoutFrameInset
            y: Theme.mediaPopoutFrameInset
            width: Theme.mediaPopoutWidth
            height: Math.max(0, mediaViewport.height - Theme.mediaPopoutFrameInset * 2)
            radius: Theme.radiusPanel
            color: Theme.mediaPanel
            transform: Translate { y: panelMotion.contentOffset }

            Item {
                id: mediaContent
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: Players.hasTrack ? contentCol.implicitHeight + Theme.pad * 2 : emptyText.implicitHeight + Theme.pad * 2

            MouseArea {
                anchors.fill: parent
            }

            Image {
                id: bgArt
                anchors.fill: parent
                source: Players.artLocal(Players.artUrl)
                fillMode: Image.PreserveAspectCrop
                visible: false
            }
            MultiEffect {
                anchors.fill: parent
                source: bgArt
                autoPaddingEnabled: false
                blurEnabled: true
                blur: Theme.mediaBgBlur
                blurMax: Theme.mediaBgBlurMax
                visible: root.hasArt
            }
            Rectangle {
                anchors.fill: parent
                radius: mediaSurface.radius
                color: "black"
                opacity: Theme.mediaBgScrim
                visible: root.hasArt
                antialiasing: true
            }

            ColumnLayout {
                id: contentCol
                visible: Players.hasTrack
                anchors.fill: parent
                anchors.margins: Theme.pad
                spacing: Theme.gap

                RowLayout {
                    id: contentRow
                    Layout.fillWidth: true
                    spacing: Theme.gap
                    transform: Translate { id: glideShift }

                    Item {
                        id: diskArea
                        Layout.preferredWidth: Theme.mediaDiskSize + (Theme.mediaRingGap + Theme.mediaRingDot) * 2
                        Layout.preferredHeight: Theme.mediaDiskSize + (Theme.mediaRingGap + Theme.mediaRingDot) * 2
                        Layout.alignment: Qt.AlignVCenter
                        opacity: root.introCover
                        transform: Translate { x: Theme.px(-35) * (1 - root.introCover); y: Theme.px(9) * (1 - root.introCover) }

                        readonly property real ringR: Theme.mediaDiskSize / 2 + Theme.mediaRingGap + Theme.mediaRingDot / 2
                        readonly property real ringCx: width / 2
                        readonly property real ringCy: height / 2
                        readonly property int dotCount: Math.max(24, Math.round(2 * Math.PI * ringR / 14))
                        property real hoverFrac: -1
                        property real lastDragDeg: 0

                        Repeater {
                            model: diskArea.dotCount

                            Rectangle {
                                readonly property real ang: -90 + index * 360 / diskArea.dotCount
                                readonly property bool lit: (index + 0.5) / diskArea.dotCount <= root.shownProgress
                                width: Theme.mediaRingDot
                                height: Theme.mediaRingDot
                                radius: width / 2
                                x: diskArea.ringCx + diskArea.ringR * Math.cos(ang * Math.PI / 180) - width / 2
                                y: diskArea.ringCy + diskArea.ringR * Math.sin(ang * Math.PI / 180) - height / 2
                                color: lit ? Theme.mediaAccent : Qt.alpha(Theme.mediaText, 0.3)
                            }
                        }

                        Rectangle {
                            visible: diskArea.hoverFrac >= 0 && !root.scrubbing && Players.seekable
                            width: Theme.mediaRingDot + 2
                            height: width
                            radius: width / 2
                            x: diskArea.ringCx + diskArea.ringR * Math.cos((-90 + diskArea.hoverFrac * 360) * Math.PI / 180) - width / 2
                            y: diskArea.ringCy + diskArea.ringR * Math.sin((-90 + diskArea.hoverFrac * 360) * Math.PI / 180) - height / 2
                            color: Theme.mediaText
                            opacity: 0.6
                        }

                        Item {
                            id: diskTurn
                            anchors.centerIn: parent
                            width: Theme.mediaDiskSize
                            height: Theme.mediaDiskSize
                            rotation: root.scrubTurn

                            MusicCoverVisual {
                                anchors.fill: parent
                                scrubbing: root.scrubbing
                            }
                        }

                        Item {
                            visible: root.scrubbing
                            anchors.centerIn: parent
                            width: Theme.mediaDiskSize
                            height: Theme.mediaDiskSize

                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                color: "black"
                                opacity: 0.55
                            }

                            Column {
                                anchors.centerIn: parent
                                width: parent.width
                                spacing: Theme.gapSmall

                                Text {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: Players.fmt(root.scrubFrac * Players.length)
                                    color: Theme.mediaText
                                    font.pixelSize: Theme.mediaScrubTimeSize
                                    font.family: Theme.fontFamily
                                    font.bold: true
                                }
                                Text {
                                    width: parent.width
                                    horizontalAlignment: Text.AlignHCenter
                                    text: "DRAG TO SEEK"
                                    color: Theme.mediaText
                                    font.pixelSize: Theme.sizeSmall
                                    font.family: Theme.fontFamily
                                }
                            }
                        }

                        MouseArea {
                            id: diskMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            acceptedButtons: Qt.LeftButton

                            function degAt(mx, my) {
                                const dx = mx - diskArea.ringCx, dy = my - diskArea.ringCy;
                                let deg = Math.atan2(dy, dx) * 180 / Math.PI + 90;
                                if (deg < 0) deg += 360;
                                return deg;
                            }

                            onPressed: mouse => {
                                if (!Players.seekable) return;
                                root.scrubbing = true;
                                root.scrubFrac = degAt(mouse.x, mouse.y) / 360;
                                diskArea.lastDragDeg = degAt(mouse.x, mouse.y);
                            }
                            onPositionChanged: mouse => {
                                if (root.scrubbing) {
                                    const deg = degAt(mouse.x, mouse.y);
                                    let d = deg - diskArea.lastDragDeg;
                                    if (d > 180) d -= 360;
                                    if (d < -180) d += 360;
                                    root.scrubTurn += d;
                                    diskArea.lastDragDeg = deg;
                                    root.scrubFrac = deg / 360;
                                } else {
                                    diskArea.hoverFrac = degAt(mouse.x, mouse.y) / 360;
                                }
                            }
                            onReleased: {
                                if (!root.scrubbing) return;
                                root.scrubbing = false;
                                Players.seekTo(Math.min(0.999, root.scrubFrac));
                                root.seekHeld = true;
                                seekHoldTimer.restart();
                            }
                            onExited: diskArea.hoverFrac = -1
                            onWheel: wheel => {
                                if (!Players.seekable) return;
                                const step = (wheel.angleDelta.y > 0 ? 5 : -5) / Players.length;
                                if (root.scrubbing) root.scrubFrac = Math.max(0, Math.min(0.999, root.scrubFrac + step));
                                else Players.seekTo(Math.max(0, Math.min(0.999, root.progress + step)));
                            }
                        }
                    }

                    MusicMetadataColumn {
                        id: metadataColumn
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        Layout.alignment: Qt.AlignVCenter
                        Layout.topMargin: -Theme.px(14)
                        introText: root.introText
                        introControls: root.introControls
                        onPlayerSwitchRequested: root.cyclePlayer()
                    }
                }

            }

            Text {
                id: emptyText
                visible: !Players.hasTrack
                anchors.centerIn: parent
                text: "Nothing playing"
                color: Theme.mediaMuted
                font.pixelSize: Theme.sizeBody
                font.family: Theme.fontFamily
            }

            }

    }
    }
}
