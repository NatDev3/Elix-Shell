import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.SystemTray
import "../../services"
import "media" as Media

PanelWindow {
    id: root

    screen: Quickshell.screens[0]
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: TrayPopup.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
    exclusionMode: ExclusionMode.Ignore
    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    visible: panelMotion.active

    readonly property real menuWidth: Theme.px(220)
    readonly property real rowHeight: Theme.px(36)
    readonly property real separatorHeight: Theme.px(9)
    readonly property real menuMargin: Theme.pad
    readonly property var rootEntries: rootOpener.children?.values ?? []
    readonly property real maxMenuHeight: height - Theme.barHeight - Theme.pad * 2
    property real popupX: Math.round(Math.max(Theme.radiusPanel + Theme.gapSmall,
        Math.min(width - menuWidth - Theme.radiusPanel - Theme.gapSmall, TrayPopup.anchorX - menuWidth / 2)))
    readonly property real popupY: Theme.barHeight
    readonly property real rootMenuHeight: Math.max(Theme.rowHeight, Math.min(maxMenuHeight,
        entriesHeight(rootEntries) + menuMargin * 2))
    readonly property real revealProgress: panelMotion.attachedProgress

    AttachedPopoutMotion {
        id: panelMotion
        requested: TrayPopup.open
        contentTravel: 0
    }

    function rowHeightAt(index, list) {
        const entry = list[index];
        if (!entry?.isSeparator)
            return rowHeight;
        return index === 0 || index === list.length - 1 || list[index - 1]?.isSeparator
            ? 0 : separatorHeight;
    }

    function entriesHeight(list) {
        let total = 0;
        for (let i = 0; i < list.length; i++)
            total += rowHeightAt(i, list);
        return total;
    }

    function resolveMenuIcon(icon) {
        if (!icon)
            return "";
        const value = String(icon);
        if (value.startsWith("file://") || value.startsWith("image://") || value.startsWith("http://") || value.startsWith("https://"))
            return value;
        if (value.startsWith("/"))
            return "file://" + value;
        const resolved = Quickshell.iconPath(value.replace(/\.(png|svg|xpm|ico)$/i, ""), true);
        return resolved ? (resolved.startsWith("/") ? "file://" + resolved : resolved) : "";
    }

    function openSubmenu(level, entry, parentX, parentY, parentPanelY, parentPanelHeight) {
        if (!entry)
            return;
        let next = TrayPopup.submenuStack.slice(0, level);
        next.push({
            entry: entry,
            parentX: parentX,
            parentY: parentY,
            parentPanelY: parentPanelY,
            parentPanelHeight: parentPanelHeight
        });
        TrayPopup.submenuStack = next;
    }

    function closeSubmenusFrom(level) {
        if (TrayPopup.submenuStack.length > level)
            TrayPopup.submenuStack = TrayPopup.submenuStack.slice(0, level);
    }

    function updatePopupHover(position) {
        let inside = position.x >= rootMenu.x && position.x <= rootMenu.x + rootMenu.width
            && position.y >= rootMenu.y && position.y <= rootMenu.y + rootMenu.height;
        for (let i = 0; !inside && i < TrayPopup.submenuStack.length; i++) {
            const panel = submenuRepeater.itemAt(i);
            if (panel && panel.visible)
                inside = position.x >= panel.x && position.x <= panel.x + panel.width
                    && position.y >= panel.y && position.y <= panel.y + panel.height;
        }
        if (inside)
            submenuCloseTimer.stop();
        else if (TrayPopup.submenuStack.length)
            submenuCloseTimer.restart();
    }

    Timer {
        id: submenuCloseTimer
        interval: 350
        onTriggered: TrayPopup.submenuStack = []
    }

    onVisibleChanged: {
        if (!visible)
            TrayPopup.clearAfterClose();
    }

    Behavior on popupX {
        enabled: TrayPopup.open && revealProgress > 0.5
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    QsMenuOpener {
        id: rootOpener
        menu: TrayPopup.item?.menu ?? null
    }

    Item {
        anchors.fill: parent
        focus: TrayPopup.open
        HoverHandler {
            onPointChanged: root.updatePopupHover(point.position)
        }
        Keys.onEscapePressed: {
            if (TrayPopup.submenuStack.length)
                TrayPopup.submenuStack = TrayPopup.submenuStack.slice(0, -1);
            else
                TrayPopup.close();
        }
    }

    MouseArea {
        anchors.fill: parent
        enabled: TrayPopup.open
        onClicked: TrayPopup.close()
    }

    Media.ConcaveCorner {
        z: 1
        x: root.popupX - size
        y: root.popupY
        size: Theme.radiusPanel
        color: Theme.bg
        mirrored: true
        visible: root.revealProgress > 0.001
    }

    Media.ConcaveCorner {
        z: 1
        x: root.popupX + root.menuWidth
        y: root.popupY
        size: Theme.radiusPanel
        color: Theme.bg
        visible: root.revealProgress > 0.001
    }

    Item {
        id: rootMenu
        z: 2
        x: root.popupX
        y: root.popupY
        width: root.menuWidth
        height: root.rootMenuHeight * root.revealProgress
        clip: true

        Rectangle {
            anchors.fill: parent
            radius: Theme.radiusPanel
            topLeftRadius: 0
            topRightRadius: 0
            color: Theme.bg
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: {}
        }

        HoverHandler {
            onHoveredChanged: {
                if (hovered)
                    submenuCloseTimer.stop();
            }
        }

        ListView {
            id: rootList
            x: root.menuMargin
            y: root.menuMargin
            width: parent.width - root.menuMargin * 2
            height: root.rootMenuHeight - root.menuMargin * 2
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            model: rootOpener.children
            property int menuLevel: 0
            property var entryValues: root.rootEntries
            property real panelX: root.popupX
            property real panelY: root.popupY
            property real panelHeight: root.rootMenuHeight
            delegate: menuEntryDelegate
        }
    }

    Repeater {
        id: submenuRepeater
        model: 4

        delegate: Item {
            id: submenuPanel
            required property int index
            readonly property var liveDescriptor: index < TrayPopup.submenuStack.length
                ? TrayPopup.submenuStack[index] : null
            property var descriptor: null
            readonly property var childEntries: submenuOpener.children?.values ?? []
            readonly property real targetHeight: Math.max(root.rowHeight, Math.min(root.maxMenuHeight,
                root.entriesHeight(childEntries) + root.menuMargin * 2))
            readonly property bool active: TrayPopup.open && liveDescriptor !== null
            readonly property bool expandRight: {
                if (!descriptor)
                    return true;
                const right = descriptor.parentX + root.menuWidth;
                const left = descriptor.parentX - root.menuWidth;
                const preferRight = descriptor.parentX + root.menuWidth / 2 < root.width / 2;
                if (preferRight)
                    return right + root.menuWidth > root.width - Theme.pad && left >= Theme.pad ? false : true;
                return left < Theme.pad && right + root.menuWidth <= root.width - Theme.pad ? true : false;
            }
            readonly property bool attached: descriptor
                ? targetHeight <= descriptor.parentPanelHeight - Theme.radiusPanel * 2
                : false
            readonly property real detachGap: attached ? 0 : Theme.gapSmall
            readonly property real restX: expandRight
                ? (descriptor?.parentX ?? root.popupX) + root.menuWidth + detachGap
                : (descriptor?.parentX ?? root.popupX) - root.menuWidth - detachGap
            readonly property real restY: {
                let low = root.popupY + Theme.pad;
                let high = root.height - targetHeight - Theme.pad;
                if (attached && descriptor) {
                    low = descriptor.parentPanelY + Theme.radiusPanel;
                    high = descriptor.parentPanelY + descriptor.parentPanelHeight - Theme.radiusPanel - targetHeight;
                }
                return Math.round(Math.max(low, Math.min(high, (descriptor?.parentY ?? root.popupY) - Theme.gapSmall)));
            }
            property real popoutProgress: active ? 1 : 0
            width: root.menuWidth * popoutProgress
            height: targetHeight
            x: expandRight
                ? restX - detachGap * (1 - popoutProgress)
                : restX + detachGap * (1 - popoutProgress) + root.menuWidth - width
            y: restY
            opacity: popoutProgress * root.revealProgress
            visible: popoutProgress > 0.001
            z: 3 + index

            onLiveDescriptorChanged: {
                if (liveDescriptor)
                    descriptor = liveDescriptor;
            }
            Component.onCompleted: {
                if (liveDescriptor)
                    descriptor = liveDescriptor;
            }
            onPopoutProgressChanged: {
                if (popoutProgress <= 0.001 && !active)
                    descriptor = null;
            }

            Behavior on popoutProgress {
                NumberAnimation { duration: submenuPanel.active ? 170 : 120; easing.type: Easing.OutCubic }
            }
            Behavior on y {
                NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
            }
            Behavior on height {
                enabled: submenuPanel.active
                NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
            }

            QsMenuOpener {
                id: submenuOpener
                menu: submenuPanel.descriptor && submenuPanel.descriptor.entry
                    ? (submenuPanel.descriptor.entry.menu
                        ? (submenuPanel.descriptor.entry.menu.menu || submenuPanel.descriptor.entry.menu)
                        : submenuPanel.descriptor.entry)
                    : null
            }

            Media.ConcaveCorner {
                z: 1
                x: submenuPanel.expandRight ? 0 : submenuPanel.width - size
                y: -size
                size: Theme.radiusPanel
                color: Theme.bg
                mirrored: !submenuPanel.expandRight
                verticalMirrored: true
                visible: submenuPanel.attached && submenuPanel.visible
            }

            Media.ConcaveCorner {
                z: 1
                x: submenuPanel.expandRight ? 0 : submenuPanel.width - size
                y: submenuPanel.height
                size: Theme.radiusPanel
                color: Theme.bg
                mirrored: !submenuPanel.expandRight
                visible: submenuPanel.attached && submenuPanel.visible
            }

            Rectangle {
                anchors.fill: parent
                radius: Theme.radiusPanel
                topLeftRadius: submenuPanel.attached && submenuPanel.expandRight ? 0 : Theme.radiusPanel
                bottomLeftRadius: submenuPanel.attached && submenuPanel.expandRight ? 0 : Theme.radiusPanel
                topRightRadius: submenuPanel.attached && !submenuPanel.expandRight ? 0 : Theme.radiusPanel
                bottomRightRadius: submenuPanel.attached && !submenuPanel.expandRight ? 0 : Theme.radiusPanel
                color: Theme.bg
                clip: true

                MouseArea {
                    anchors.fill: parent
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: {}
                }

                HoverHandler {
                    onHoveredChanged: {
                        if (hovered)
                            submenuCloseTimer.stop();
                    }
                }

                ListView {
                    id: submenuList
                    x: root.menuMargin - (submenuPanel.expandRight ? 0 : root.menuWidth - submenuPanel.width)
                    y: root.menuMargin
                    width: root.menuWidth - root.menuMargin * 2
                    height: parent.height - root.menuMargin * 2
                    clip: true
                    interactive: contentHeight > height
                    boundsBehavior: Flickable.StopAtBounds
                    model: submenuOpener.children
                    property int menuLevel: submenuPanel.index + 1
                    property var entryValues: submenuPanel.childEntries
                    property real panelX: submenuPanel.restX
                    property real panelY: submenuPanel.restY
                    property real panelHeight: submenuPanel.targetHeight
                    delegate: menuEntryDelegate
                }
            }
        }
    }

    Component {
        id: menuEntryDelegate

        Item {
            id: menuRow
            required property var modelData
            required property int index
            readonly property var menuList: ListView.view
            readonly property bool separator: modelData?.isSeparator ?? false
            readonly property bool hasChildren: modelData?.hasChildren ?? false
            readonly property bool enabledEntry: modelData?.enabled ?? false
            width: menuList.width
            height: root.rowHeightAt(index, menuList.entryValues)
            opacity: enabledEntry || separator ? 1 : 0.45

            Rectangle {
                anchors.fill: parent
                visible: !menuRow.separator
                radius: Theme.radiusCard
                color: rowMouse.containsMouse ? Theme.hover : "transparent"

                Image {
                    id: rowIcon
                    anchors.left: parent.left
                    anchors.leftMargin: Theme.gap
                    anchors.verticalCenter: parent.verticalCenter
                    width: source !== "" ? Theme.sizeBody : 0
                    height: Theme.sizeBody
                    source: root.resolveMenuIcon(menuRow.modelData?.icon)
                    sourceSize: Qt.size(width, height)
                    fillMode: Image.PreserveAspectFit
                    visible: status === Image.Ready
                }

                Text {
                    anchors.left: rowIcon.visible ? rowIcon.right : parent.left
                    anchors.leftMargin: Theme.gap
                    anchors.right: trailing.left
                    anchors.rightMargin: Theme.gap
                    anchors.verticalCenter: parent.verticalCenter
                    text: menuRow.modelData?.text ?? ""
                    textFormat: Text.PlainText
                    color: Theme.text
                    font.pixelSize: Theme.sizeBody
                    font.family: Theme.fontFamily
                    elide: Text.ElideRight
                }

                Text {
                    id: trailing
                    anchors.right: parent.right
                    anchors.rightMargin: Theme.gap
                    anchors.verticalCenter: parent.verticalCenter
                    text: menuRow.hasChildren
                        ? (menuRow.menuList.panelX < root.width / 2 ? "›" : "‹")
                        : (menuRow.modelData?.checkState === Qt.Checked ? "✓" : "")
                    color: Theme.text
                    font.pixelSize: Theme.sizeBody
                    font.family: Theme.fontFamily
                }

                MouseArea {
                    id: rowMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: menuRow.enabledEntry
                    cursorShape: Qt.PointingHandCursor
                    onEntered: {
                        if (menuRow.hasChildren) {
                            root.openSubmenu(menuRow.menuList.menuLevel, menuRow.modelData,
                                menuRow.menuList.panelX,
                                rootMenu.y + menuRow.mapToItem(rootMenu, 0, 0).y,
                                menuRow.menuList.panelY,
                                menuRow.menuList.panelHeight);
                        } else {
                            root.closeSubmenusFrom(menuRow.menuList.menuLevel);
                        }
                    }
                    onClicked: {
                        if (!menuRow.hasChildren) {
                            menuRow.modelData.triggered();
                            TrayPopup.close();
                        }
                    }
                }
            }

            Rectangle {
                visible: menuRow.separator && menuRow.height > 0
                width: parent.width - Theme.gap * 2
                height: 1
                anchors.centerIn: parent
                color: Qt.alpha(Theme.muted, 0.35)
            }
        }
    }
}
