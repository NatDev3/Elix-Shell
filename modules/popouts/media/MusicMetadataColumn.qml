import QtQuick
import QtQuick.Layouts
import ".."
import "../../../services"

// Title / artist / pills / seek / transport column, adapted from Anserin
ColumnLayout {
    id: metadataColumn

    signal playerSwitchRequested()

    // Intro progress 0..1, driven by the shell's intro animation.
    property real introText: 1
    property real introControls: 1

    // PipeWire descriptions are long ("Built-in Audio Analog Stereo") and
    // read badly in a pill, so shorten them to the device family.
    function shortSinkName(name) {
        if (!name) return "No output";
        if (/\bHDMI\b/i.test(name)) return "HDMI";
        if (/\b(?:DisplayPort|DP)\b/i.test(name)) return "DisplayPort";
        if (name.startsWith("Built-in Audio")) return "Built-in Audio";

        let shortName = name
            .replace(/\b(?:Navi\s+\d+(?:\/\d+)?|Raven Ridge|Rembrandt|Raphael|Cezanne|Renoir|Mendocino|Alder Lake|Raptor Lake|Meteor Lake|Tiger Lake)\b/gi, " ")
            .replace(/\b(?:Audio Controller|AMD|NVIDIA|Intel|Radeon|GeForce)\b/gi, " ")
            .replace(/\s+(?:Analog|Digital) Stereo$/i, "")
            .replace(/\s+(?:Stereo|Mono)$/i, "")
            .replace(/\s+/g, " ")
            .trim();
        if (!shortName) shortName = "Audio output";

        const maxLength = Theme.mediaSinkNameMaxLength;
        return shortName.length > maxLength ? shortName.slice(0, maxLength - 1) + "…" : shortName;
    }

    readonly property string volumeGlyph: !Audio.sink || Audio.sink.audio.muted ? "\uf026" : (Audio.sink.audio.volume < 0.5 ? "\uf027" : "\uf028")

    component PillButton: Rectangle {
        id: pillBtn
        property string buttonText: ""
        property string buttonIcon: ""
        property color textColor: Theme.text
        property color bgColor: Theme.surface0
        property bool clickable: true
        signal clicked

        implicitWidth: Math.min(
            pillLabel.implicitWidth + (pillIcon.visible ? pillIcon.implicitWidth + Theme.gapSmall : 0)
                + Theme.mediaPillHorizontalPadding * 2,
            Theme.mediaPillMaxWidth
        )
        implicitHeight: Theme.mediaPillHeight
        Layout.maximumWidth: Theme.mediaPillMaxWidth
        radius: Theme.radiusCard
        color: btnMouse.containsMouse && clickable ? Theme.surface1 : bgColor

        Text {
            id: pillIcon
            x: Theme.mediaPillHorizontalPadding
            width: implicitWidth
            visible: pillBtn.buttonIcon !== ""
            text: pillBtn.buttonIcon
            color: Theme.muted
            font.pixelSize: Theme.mediaPillText
            font.family: Theme.iconFontFamily
            anchors.verticalCenter: parent.verticalCenter
        }
        Text {
            id: pillLabel
            anchors.left: pillIcon.visible ? pillIcon.right : parent.left
            anchors.leftMargin: pillIcon.visible ? Theme.gapSmall : Theme.mediaPillHorizontalPadding
            anchors.right: parent.right
            anchors.rightMargin: Theme.mediaPillHorizontalPadding
            text: pillBtn.buttonText
            color: pillBtn.textColor
            font.pixelSize: Theme.mediaPillText
            font.family: Theme.fontFamily
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            maximumLineCount: 1
        }

        MouseArea {
            id: btnMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: clickable ? Qt.PointingHandCursor : Qt.ArrowCursor
            enabled: pillBtn.clickable
            onClicked: pillBtn.clicked()
        }
    }

    component TransportButton: Rectangle {
        id: transportBtn
        property string glyph: ""
        property int glyphSize: Theme.mediaTransportGlyphSmall
        property bool canDo: true
        property color idleColor: Theme.mediaMuted
        property color hoverColor: Theme.mediaText
        property string accessibleLabel: "Media control"
        signal clicked

        radius: Theme.radiusCard
        color: "transparent"
        Accessible.name: accessibleLabel
        Accessible.role: Accessible.Button

        Text {
            anchors.centerIn: parent
            text: transportBtn.glyph
            color: !transportBtn.canDo ? Theme.mediaMuted : (btnMouse.containsMouse ? transportBtn.hoverColor : transportBtn.idleColor)
            font.pixelSize: transportBtn.glyphSize
            font.family: Theme.iconFontFamily
            scale: btnMouse.containsMouse && transportBtn.canDo ? 1.08 : 1.0

            Behavior on scale {
                NumberAnimation { duration: 120; easing.type: Easing.OutCubic }
            }
        }

        MouseArea {
            id: btnMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            enabled: transportBtn.canDo
            onClicked: transportBtn.clicked()
        }
    }

    spacing: Theme.px(12)

    ColumnLayout {
        id: titleMetadata
        objectName: "music-title-block"
        Layout.fillWidth: true
        z: 1
        spacing: Theme.px(6)
        opacity: metadataColumn.introText
        transform: Translate { x: Theme.px(25) * (1 - metadataColumn.introText) }

        Item {
            id: titleClipRect
            objectName: "music-title-viewport"
            Layout.minimumWidth: 0
            // The running binding owns start/stop; a restart() call here
            // would imperatively overwrite it.
            onWidthChanged: marqueeContainer.x = 0
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.px(25)
            clip: true

            property int marqueeSpacing: Theme.mediaMarqueeSpacing

            Item {
                id: marqueeContainer
                height: parent.height

                Row {
                    spacing: titleClipRect.marqueeSpacing
                    Text {
                        id: titleTextMain
                        text: Players.title !== "" ? Players.title : "Nothing playing"
                        textFormat: Text.PlainText
                        color: Theme.mediaText
                        font.pixelSize: Theme.mediaTitleSize
                        font.family: Theme.fontFamily
                        font.bold: true

                        onTextChanged: marqueeContainer.x = 0
                    }
                    Text {
                        id: titleTextClone
                        text: titleTextMain.text
                        textFormat: Text.PlainText
                        color: Theme.mediaText
                        font.pixelSize: Theme.mediaTitleSize
                        font.family: Theme.fontFamily
                        font.bold: true
                        visible: titleTextMain.implicitWidth > titleClipRect.width
                    }
                }

                SequentialAnimation on x {
                    id: titleAnim
                    loops: Animation.Infinite
                    running: Popouts.mediaOpen && Players.hasTrack && titleTextMain.implicitWidth > titleClipRect.width
                    onRunningChanged: if (running) marqueeContainer.x = 0

                    PauseAnimation { duration: 3000 }
                    NumberAnimation {
                        from: 0
                        to: -(titleTextMain.implicitWidth + titleClipRect.marqueeSpacing)
                        duration: (titleTextMain.implicitWidth + titleClipRect.marqueeSpacing) * 25
                    }
                    PropertyAction { target: marqueeContainer; property: "x"; value: 0 }
                }
            }
        }

        Text {
            text: Players.artist !== "" ? "By " + Players.artist : "By Unknown artist"
            textFormat: Text.PlainText
            color: Theme.mediaText
            font.pixelSize: Theme.mediaBySize
            font.family: Theme.fontFamily
            font.bold: true
            elide: Text.ElideRight
            maximumLineCount: 1
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.px(18)
        }

        Text {
            visible: Players.album !== ""
            text: Players.album
            textFormat: Text.PlainText
            color: Theme.mediaAccent
            font.pixelSize: Theme.mediaBySize
            font.family: Theme.fontFamily
            elide: Text.ElideRight
            maximumLineCount: 1
            Layout.fillWidth: true
        }

        GridLayout {
            columns: 2
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            columnSpacing: Theme.px(9)
            rowSpacing: Theme.px(6)
            PillButton {
                id: devicePill
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: Theme.mediaPillMaxWidth
                Layout.preferredHeight: Theme.mediaPillHeight
                buttonIcon: "\uf028"
                buttonText: metadataColumn.shortSinkName(Audio.nodeName(Audio.sink))
                textColor: Theme.text
                bgColor: Theme.surface0
                onClicked: Popouts.toggleVolume("outputs")
            }
            PillButton {
                id: sourceCyclePill
                visible: Players.withTrack.length >= 2
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: Theme.mediaPillMaxWidth
                Layout.preferredHeight: Theme.mediaPillHeight
                buttonText: Players.identity + " \uf054"
                textColor: Theme.mauve
                bgColor: Theme.surface0
                onClicked: metadataColumn.playerSwitchRequested()
            }
            PillButton {
                id: sourcePill
                visible: Players.withTrack.length < 2
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: Theme.mediaPillMaxWidth
                Layout.preferredHeight: Theme.mediaPillHeight
                buttonText: "via " + Players.identity
                textColor: Theme.subtext0
                bgColor: Theme.surface0
                clickable: false
            }
        }
    }

    ColumnLayout {
        id: seekColumn
        Layout.fillWidth: true
        Layout.topMargin: -Theme.px(6)
        spacing: Theme.px(2)
        opacity: metadataColumn.introControls
        transform: Translate { x: Theme.px(18) * (1 - metadataColumn.introControls); y: Theme.px(9) * (1 - metadataColumn.introControls) }

        WavySeekBar {
            id: progBar
            objectName: "music-seek"
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.mediaSeekHeight
            Layout.topMargin: -Theme.px(16)
            Layout.bottomMargin: -Theme.px(2)
            Layout.alignment: Qt.AlignVCenter
            from: 0.0
            to: Players.length > 0 ? Players.length : 100.0
            playing: Players.isPlaying
            waveColor: Theme.mediaAccent

            property bool seekPending: false

            Timer {
                id: seekTimer
                interval: 1000
                onTriggered: progBar.seekPending = false
            }

            // Follows playback when not being dragged, without fighting
            // the drag (a plain value binding breaks on drag — same
            // pattern as VolumePopout's sliders). Also holds the dragged
            // value for 1s after a seek, so the bar doesn't snap back to
            // the old position while the player catches up.
            Binding {
                target: progBar
                property: "value"
                value: Players.position
                when: !progBar.isDragging && !progBar.seekPending
            }

            onMoved: val => {
                if (Players.seekable && Players.length > 0) {
                    progBar.seekPending = true;
                    seekTimer.restart();
                    progBar.value = val;
                    Players.seekTo(val / Players.length);
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: Players.fmt((progBar.isDragging || progBar.seekPending) ? progBar.value : Players.position)
                color: Theme.mediaText
                font.bold: true
                font.pixelSize: Theme.sizeSmall
                font.family: Theme.fontFamily
            }
            Item { Layout.fillWidth: true }
            Text {
                text: Players.fmt(Players.length)
                color: Theme.mediaText
                font.bold: true
                font.pixelSize: Theme.sizeSmall
                font.family: Theme.fontFamily
            }
        }
    }

    RowLayout {
        id: transportRow
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignVCenter
        spacing: Theme.gapSmall
        opacity: metadataColumn.introControls
        transform: Translate { y: Theme.px(18) * (1 - metadataColumn.introControls) }

        Item { Layout.preferredWidth: Theme.px(14) }

        TransportButton {
            id: prevMediaBtn
            objectName: "music-previous"
            accessibleLabel: "Previous track"
            Layout.preferredWidth: Theme.mediaTransportSmall
            Layout.preferredHeight: Theme.mediaTransportSmall
            glyph: "\uf048"
            glyphSize: Theme.mediaTransportGlyphSmall
            canDo: Players.canGoPrevious
            idleColor: Theme.mediaText
            hoverColor: Theme.mediaAccent
            Layout.alignment: Qt.AlignVCenter
            onClicked: if (Players.canGoPrevious) Players.prevTrack()
        }

        TransportButton {
            id: playPauseBtn
            objectName: "music-play-pause"
            accessibleLabel: Players.isPlaying ? "Pause" : "Play"
            Layout.preferredWidth: Theme.mediaTransportPlay
            Layout.preferredHeight: Theme.mediaTransportPlay
            glyph: Players.isPlaying ? "\uf04c" : "\uf04b"
            glyphSize: Theme.mediaTransportGlyphPlay
            canDo: true
            idleColor: Theme.mediaText
            hoverColor: Theme.mediaAccent
            Layout.alignment: Qt.AlignVCenter
            onClicked: Players.playPause()
        }

        TransportButton {
            id: nextMediaBtn
            objectName: "music-next"
            accessibleLabel: "Next track"
            Layout.preferredWidth: Theme.mediaTransportSmall
            Layout.preferredHeight: Theme.mediaTransportSmall
            glyph: "\uf051"
            glyphSize: Theme.mediaTransportGlyphSmall
            canDo: Players.canGoNext
            idleColor: Theme.mediaText
            hoverColor: Theme.mediaAccent
            Layout.alignment: Qt.AlignVCenter
            onClicked: if (Players.canGoNext) Players.nextTrack()
        }

        Item { Layout.fillWidth: true }

        RowLayout {
            id: volumeControls
            Layout.alignment: Qt.AlignVCenter | Qt.AlignRight
            spacing: Theme.gapSmall

            Rectangle {
                Layout.preferredWidth: Theme.mediaVolMuteSize
                Layout.preferredHeight: Theme.mediaVolMuteSize
                radius: width / 2
                color: muteMouse.containsMouse ? Theme.mediaSurfaceHover : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: metadataColumn.volumeGlyph
                    font.pixelSize: Theme.mediaVolGlyphSize
                    font.family: Theme.iconFontFamily
                    color: Audio.sink && Audio.sink.audio.muted ? Theme.mediaMuted : Theme.mediaAccent
                }

                MouseArea {
                    id: muteMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    enabled: Audio.sink !== null
                    onClicked: Audio.toggleMute(Audio.sink)
                }
            }

            ThemedSlider {
                id: volSlider
                Layout.preferredWidth: Theme.mediaInlineVolumeSliderWidth
                Layout.preferredHeight: Theme.px(32)
                trackHeight: Theme.mediaVolTrackHeight
                handleSize: Theme.mediaVolHandleSize
                trackColor: Theme.mediaTrack
                fillColor: Theme.mediaAccent
                handleColor: Theme.mediaHandle
                handleBorderColor: Theme.mediaAccent
                from: 0
                to: 1
                enabled: Audio.sink !== null
                onMoved: Audio.setVolume(Audio.sink, value)

                Binding {
                    target: volSlider
                    property: "value"
                    value: (Audio.sink && Audio.sink.audio.muted) ? 0 : Math.min(1, Audio.sink?.audio.volume ?? 0)
                    when: !volSlider.pressed
                }
            }
        }

        Item { Layout.preferredWidth: Theme.px(14) }
    }
}
