import QtQuick
import QtQuick.Effects
import "../../../services"

// Vinyl disc, adapted from Anserin
Item {
    id: coverVisual

    // Set by the shell while a rim-drag scrub is in progress; pauses the spin.
    property bool scrubbing: false

    readonly property bool hasArt: Players.artLocal(Players.artUrl) !== ""

    property real availableRadius: width / 2
    property real artRadius: availableRadius
    property real maxBarHeight: availableRadius - artRadius

    Item {
        id: discAndVisGroup
        objectName: "music-record-effects"
        anchors.centerIn: parent
        width: coverVisual.artRadius * 2
        height: coverVisual.artRadius * 2

        readonly property bool isPlaying: Players.isPlaying
        property real bassLvl: 0
        property real kickLvl: 0

        property real targetScale: isPlaying ? (1.0 + (bassLvl * 0.0135) + (kickLvl * 0.027)) : 0.90
        property real targetBounceY: isPlaying ? -(kickLvl * coverVisual.artRadius * 0.02025) : 0
        property real targetTilt: isPlaying ? (bassLvl - 0.3) * 0.9 : 0

        anchors.verticalCenterOffset: targetBounceY
        rotation: targetTilt
        scale: targetScale

        Behavior on anchors.verticalCenterOffset { SpringAnimation { spring: 4.8; damping: 0.38; mass: 0.85 } }
        Behavior on rotation { SpringAnimation { spring: 2.8; damping: 0.52; mass: 0.95 } }
        Behavior on scale { SpringAnimation { spring: 5.2; damping: 0.35; mass: 0.75 } }

        Rectangle {
            anchors.centerIn: parent
            width: (coverVisual.artRadius * 2) + (coverVisual.maxBarHeight * 2.2)
            height: width
            radius: width / 2
            color: Theme.mediaAccent
            opacity: discAndVisGroup.isPlaying ? (0.005 + (discAndVisGroup.bassLvl * 0.035)) : 0.0
            scale: 0.985 + (discAndVisGroup.bassLvl * 0.0375)
            Behavior on opacity { NumberAnimation { duration: 120; easing.type: Easing.OutQuad } }
            Behavior on scale { SpringAnimation { spring: 4.2; damping: 0.38; mass: 0.8 } }
        }

        Rectangle {
            anchors.centerIn: parent
            width: (coverVisual.artRadius * 2) + (coverVisual.maxBarHeight * 1.5)
            height: width
            radius: width / 2
            color: Theme.mediaAccent
            opacity: discAndVisGroup.isPlaying ? (0.01 + (discAndVisGroup.kickLvl * 0.055)) : 0.0
            scale: 0.992 + (discAndVisGroup.kickLvl * 0.02625)
            Behavior on opacity { NumberAnimation { duration: 40; easing.type: Easing.OutCubic } }
            Behavior on scale { SpringAnimation { spring: 5.2; damping: 0.34; mass: 0.6 } }
        }

        Item {
            id: discContainer
            anchors.fill: parent

            Rectangle {
                z: -1
                anchors.centerIn: parent
                width: parent.width + Theme.px(12)
                height: parent.height + Theme.px(12)
                radius: width / 2
                color: Theme.mediaAccent
                opacity: discAndVisGroup.isPlaying ? (0.35 + discAndVisGroup.kickLvl * 0.25) : 0.0
                Behavior on opacity { NumberAnimation { duration: 500 } }
                layer.enabled: true
                layer.effect: MultiEffect { blurEnabled: true; blurMax: 32; blur: 1.0 }
            }

            Rectangle {
                id: vinylBase
                objectName: "music-record-disc"
                anchors.fill: parent
                radius: width / 2
                color: Theme.mediaSurface
                border.width: 0
                border.color: discAndVisGroup.isPlaying ? Theme.mediaAccent : Theme.mediaMuted
                Behavior on border.color { ColorAnimation { duration: 500 } }

                NumberAnimation on rotation {
                    from: 0; to: 360; duration: 25000
                    loops: Animation.Infinite
                    running: Popouts.mediaOpen
                    // Only pause an active animation. Setting paused while
                    // running is false makes Qt emit setPaused() warnings.
                    paused: Popouts.mediaOpen && (!discAndVisGroup.isPlaying || !coverVisual.hasArt || coverVisual.scrubbing)
                }

                Item {
                    anchors.fill: parent
                    anchors.margins: vinylBase.border.width

                    Rectangle {
                        id: maskRect
                        anchors.fill: parent
                        radius: width / 2
                        visible: false
                        layer.enabled: true
                    }

                    Item {
                        id: artMaskedContainer
                        anchors.fill: parent
                        layer.enabled: true
                        layer.effect: MultiEffect { maskEnabled: true; maskSource: maskRect }

                        Item {
                            id: artCrossfader
                            anchors.fill: parent
                            property string artSource: {
                                const u = Players.artLocal(Players.artUrl);
                                if (!u) return "";
                                return (u.startsWith("file://") || u.startsWith("http")) ? u : "file://" + u;
                            }
                            property bool showingA: true

                            Image {
                                id: artImgA
                                anchors.fill: parent
                                fillMode: Image.PreserveAspectCrop
                                opacity: artCrossfader.showingA && status === Image.Ready ? 1.0 : 0.0
                                Behavior on opacity { NumberAnimation { duration: 650; easing.type: Easing.InOutQuad } }
                            }

                            Image {
                                id: artImgB
                                anchors.fill: parent
                                fillMode: Image.PreserveAspectCrop
                                opacity: !artCrossfader.showingA && status === Image.Ready ? 1.0 : 0.0
                                Behavior on opacity { NumberAnimation { duration: 650; easing.type: Easing.InOutQuad } }
                            }

                            onArtSourceChanged: {
                                if (!artSource) { artImgA.source = ""; artImgB.source = ""; return; }
                                if (showingA) { artImgB.source = artSource; showingA = false; }
                                else { artImgA.source = artSource; showingA = true; }
                            }

                            Component.onCompleted: {
                                if (artSource) { artImgA.source = artSource; showingA = true; }
                            }
                        }
                    }

                    Rectangle {
                        id: fallbackPlaceholder
                        anchors.fill: parent
                        radius: width / 2
                        color: Theme.mediaPanel
                        opacity: (Players.hasTrack && coverVisual.hasArt) ? 0.0 : 1.0
                        Behavior on opacity { NumberAnimation { duration: 400 } }
                        Text {
                            anchors.centerIn: parent
                            text: "\uf001"
                            font.pixelSize: parent.width * 0.26
                            font.family: Theme.iconFontFamily
                            color: Theme.mediaMuted
                        }
                    }

                    Rectangle {
                        id: discTinter
                        anchors.fill: parent
                        radius: width / 2
                        color: {
                            let m = Theme.mediaAccent;
                            return Qt.rgba(m.r, m.g, m.b, 0.08 + (discAndVisGroup.kickLvl * 0.08));
                        }
                        opacity: (Players.hasTrack && coverVisual.hasArt) ? 1.0 : 0.0
                        Behavior on opacity { NumberAnimation { duration: 600 } }
                    }

                    Repeater {
                        model: [0.92, 0.84, 0.76, 0.68, 0.60, 0.52, 0.44]
                        delegate: Rectangle {
                            anchors.centerIn: parent
                            width: parent.width * modelData
                            height: width
                            radius: width / 2
                            color: "transparent"
                            border.color: index % 2 === 0 ? "#ffffff" : "#000000"
                            border.width: 1
                            opacity: (index % 2 === 0 ? 0.035 : 0.06) + (discAndVisGroup.bassLvl * 0.02)
                            antialiasing: true
                        }
                    }

                    Rectangle {
                        anchors.centerIn: parent
                        width: parent.width * 0.28
                        height: width
                        radius: width / 2
                        color: Theme.mediaPanel
                        opacity: 0.96
                        scale: 1.0 + (discAndVisGroup.kickLvl * 0.0135)
                        border.width: 1.5
                        border.color: {
                            let m = Theme.mediaAccent;
                            return Qt.rgba(m.r, m.g, m.b, 0.45 + (discAndVisGroup.kickLvl * 0.4));
                        }
                        Behavior on scale { SpringAnimation { spring: 6.0; damping: 0.32; mass: 0.5 } }

                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width * 0.68
                            height: width
                            radius: width / 2
                            color: Theme.mediaSurfaceHover
                            border.width: 1
                            border.color: Qt.rgba(1, 1, 1, 0.18)

                            Rectangle {
                                anchors.centerIn: parent
                                width: parent.width * 0.38
                                height: width
                                radius: width / 2
                                color: Theme.mediaPanel
                            }
                        }
                    }
                }
            }
        }
    }
}
