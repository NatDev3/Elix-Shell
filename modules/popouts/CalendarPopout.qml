import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../../services"

Scope {
    id: root

    property date today: new Date()
    property int year: today.getFullYear()
    property int month: today.getMonth()

    readonly property var cells: {
        const first = new Date(year, month, 1);
        const start = new Date(year, month, 1 - (first.getDay() + 6) % 7);
        const out = [];
        for (let i = 0; i < 42; i++)
            out.push(new Date(start.getFullYear(), start.getMonth(), start.getDate() + i));
        return out;
    }

    function shift(step) {
        const d = new Date(year, month + step, 1);
        year = d.getFullYear();
        month = d.getMonth();
    }

    IpcHandler {
        target: "calendar"
        function toggle(): void { Popouts.toggleCalendar(); }
    }

    PanelWindow {
        visible: panelMotion.active
        screen: Quickshell.screens[0]
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: Popouts.calendarOpen ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
        exclusionMode: ExclusionMode.Ignore
        anchors { top: true; bottom: true; left: true; right: true }
        color: "transparent"

        AttachedPopoutMotion {
            id: panelMotion
            requested: Popouts.calendarOpen
        }

        onVisibleChanged: {
            if (visible) {
                root.today = new Date();
                root.year = root.today.getFullYear();
                root.month = root.today.getMonth();
            }
        }

        Item {
            anchors.fill: parent
            focus: Popouts.calendarOpen
            Keys.onEscapePressed: Popouts.closeAll()
        }

        Rectangle {
            anchors.fill: parent
            color: "black"
            opacity: 0.3 * panelMotion.attachedProgress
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
                height: col.implicitHeight + Theme.pad * 2
                y: 0
            }
        }

        AttachedPopoutCorners { parent: popoutSlide; target: calendarCard }

        Rectangle {
            id: calendarCard
            parent: popoutSlide
            anchors.horizontalCenter: parent.horizontalCenter
            y: 0
            width: Theme.calendarCell * 7 + Theme.pad * 2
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
                spacing: Theme.gap
                transform: Translate { y: panelMotion.contentOffset }

                Item {
                    width: parent.width
                    height: Theme.headerHeight

                    Text {
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: Qt.locale().standaloneMonthName(root.month) + " " + root.year
                        color: Theme.text
                        font.pixelSize: Theme.sizeTitle
                        font.family: Theme.fontFamily
                        font.bold: true
                    }

                    Row {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: Theme.gapSmall

                        Item {
                            width: Theme.wsSlot
                            height: Theme.wsSlot
                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.radiusCard
                                color: prevMouse.containsMouse ? Theme.hover : "transparent"
                            }
                            Text {
                                anchors.centerIn: parent
                                text: "\uf053"
                                color: Theme.text
                                font.pixelSize: Theme.sizeBody
                                font.family: Theme.iconFontFamily
                            }
                            MouseArea {
                                id: prevMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.shift(-1)
                            }
                        }

                        Item {
                            width: Theme.wsSlot
                            height: Theme.wsSlot
                            Rectangle {
                                anchors.fill: parent
                                radius: Theme.radiusCard
                                color: nextMouse.containsMouse ? Theme.hover : "transparent"
                            }
                            Text {
                                anchors.centerIn: parent
                                text: "\uf054"
                                color: Theme.text
                                font.pixelSize: Theme.sizeBody
                                font.family: Theme.iconFontFamily
                            }
                            MouseArea {
                                id: nextMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.shift(1)
                            }
                        }
                    }
                }

                Row {
                    width: parent.width
                    Repeater {
                        model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
                        Text {
                            required property string modelData
                            required property int index
                            width: Theme.calendarCell
                            horizontalAlignment: Text.AlignHCenter
                            text: modelData
                            color: index >= 5 ? Qt.alpha(Theme.accent, 0.8) : Theme.muted
                            font.pixelSize: Theme.sizeSmall
                            font.family: Theme.fontFamily
                        }
                    }
                }

                Grid {
                    width: parent.width
                    columns: 7

                    Repeater {
                        model: root.cells

                        Item {
                            required property date modelData
                            readonly property bool inMonth: modelData.getMonth() === root.month
                            readonly property bool isToday: modelData.toDateString() === root.today.toDateString()
                            width: Theme.calendarCell
                            height: Theme.calendarCell

                            Rectangle {
                                anchors.centerIn: parent
                                width: Theme.calendarCell - Theme.gapSmall * 2
                                height: Theme.calendarCell - Theme.gapSmall * 2
                                radius: width / 2
                                color: Theme.accent
                                visible: parent.isToday
                            }

                            Text {
                                anchors.centerIn: parent
                                text: parent.modelData.getDate()
                                font.pixelSize: Theme.sizeBody
                                font.family: Theme.fontFamily
                                font.bold: parent.isToday
                                color: parent.isToday ? Theme.bg : parent.inMonth ? Theme.text : Theme.muted
                            }
                        }
                    }
                }
            }

            WheelHandler {
                onWheel: event => root.shift(event.angleDelta.y < 0 ? 1 : -1)
            }
        }
    }
}
