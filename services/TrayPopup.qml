pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: root

    property bool open: false
    property var item: null
    property real anchorX: 0
    property real anchorY: 0
    property var submenuStack: []

    function toggle(trayItem, x, y) {
        if (root.open && root.item === trayItem) {
            close();
            return;
        }

        root.item = trayItem;
        root.anchorX = x;
        root.anchorY = y;
        root.submenuStack = [];
        root.open = true;
    }

    function close() {
        root.open = false;
    }

    function clearAfterClose() {
        if (root.open)
            return;
        root.item = null;
        root.submenuStack = [];
    }
}
