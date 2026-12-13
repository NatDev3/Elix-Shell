pragma Singleton
import QtQuick
import Quickshell

Singleton {
    id: root
    property bool volumeOpen: false
    property bool wifiOpen: false
    property bool bluetoothOpen: false
    property bool powerOpen: false
    property bool launcherOpen: false
    property bool notifCenterOpen: false
    property bool powerProfileOpen: false
    property bool mediaOpen: false
    property bool calendarOpen: false

    property string volumeTab: "outputs" // tab the audio popout opens on
    property string pendingOpen: ""

    readonly property bool anyOpen: volumeOpen || wifiOpen || bluetoothOpen || powerOpen || launcherOpen || notifCenterOpen || powerProfileOpen || mediaOpen || calendarOpen

    function toggleVolume(tab) { volumeTab = tab ?? "outputs"; openOnly("volume"); }
    function toggleWifi() { openOnly("wifi"); }
    function toggleBluetooth() { openOnly("bluetooth"); }
    function togglePower() { openOnly("power"); }
    function toggleLauncher() { openOnly("launcher"); }
    function toggleNotifCenter() { openOnly("notifCenter"); }
    function togglePowerProfile() { openOnly("powerProfile"); }
    function toggleMedia() { openOnly("media"); }
    function toggleCalendar() { openOnly("calendar"); }

    function closeAll() {
        switchDelay.stop();
        pendingOpen = "";
        volumeOpen = false;
        wifiOpen = false;
        bluetoothOpen = false;
        powerOpen = false;
        launcherOpen = false;
        notifCenterOpen = false;
        powerProfileOpen = false;
        mediaOpen = false;
        calendarOpen = false;
    }

    function openOnly(which) {
        const key = which + "Open";
        if (switchDelay.running) {
            pendingOpen = pendingOpen === which ? "" : which;
            return;
        }

        if (root[key]) {
            closeAll();
            return;
        }

        const shouldWaitForExit = root.anyOpen;
        closeAll();
        if (shouldWaitForExit) {
            pendingOpen = which;
            switchDelay.restart();
        } else {
            root[key] = true;
        }
    }

    Timer {
        id: switchDelay
        interval: 250
        onTriggered: {
            const next = root.pendingOpen;
            root.pendingOpen = "";
            if (next)
                root[next + "Open"] = true;
        }
    }
}
