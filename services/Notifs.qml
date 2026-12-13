pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Services.Notifications

Singleton {
    id: root
    property var list: []
    readonly property var popups: list.filter(n => n.popup)

    property int unread: 0
    property bool dnd: false

    function toggleDnd() { dnd = !dnd; }
    function markRead() { unread = 0; }

    function add(n) {
        const entry = entryComp.createObject(root, { notification: n, popup: !root.dnd });
        list = [entry, ...list];
        unread++;
    }

    function clear() {
        for (const n of list.slice()) n.close();
        unread = 0;
    }

    NotificationServer {
        onNotification: n => {
            n.tracked = true;
            root.add(n);
        }
    }

    Component {
        id: entryComp
        QtObject {
            id: entry
            required property Notification notification
            property bool popup: true
            property string summary: ""
            property string body: ""
            property string appName: ""

            Component.onCompleted: {
                summary = notification?.summary ?? "";
                body = notification?.body ?? "";
                appName = notification?.appName ?? "";
            }

            function close() {
                notification.dismiss();
                const i = root.list.indexOf(entry);
                if (i >= 0)
                    root.list = root.list.slice(0, i).concat(root.list.slice(i + 1));
                entry.destroy();
            }

            property Timer dismissTimer: Timer {
                running: entry.popup
                interval: 5000
                onTriggered: entry.popup = false
            }
        }
    }
}
