pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

Singleton {
    id: root

    property bool daemonRunning: false
    property bool daemonChecked: false
    property int pendingProfile: -1
    property bool switchFailed: false

    property int profile: PowerProfiles.profile
    property bool hasPerformance: PowerProfiles.hasPerformanceProfile

    property string profileName: {
        switch (PowerProfiles.profile) {
            case PowerProfile.PowerSaver: return "Power Saver";
            case PowerProfile.Performance: return "Performance";
            default: return "Balanced";
        }
    }

    property string profileShort: {
        switch (PowerProfiles.profile) {
            case PowerProfile.PowerSaver: return "Saver";
            case PowerProfile.Performance: return "Performance";
            default: return "Balanced";
        }
    }

    // Live power draw in watts (absolute value; it is the charge rate
    // while charging, the drain rate while on battery).
    property real watts: Math.abs(UPower.displayDevice?.changeRate ?? 0)

    property string degradationText: {
        switch (PowerProfiles.degradationReason) {
            case PerformanceDegradationReason.LapDetected: return "On your lap — keeping cool, performance is limited";
            case PerformanceDegradationReason.HighTemperature: return "Running hot — performance is limited until it cools down";
            default: return "";
        }
    }

    function setProfile(p) {
        if (!daemonRunning) return;
        if (p === PowerProfile.Performance && !PowerProfiles.hasPerformanceProfile) return;
        switchFailed = false;
        if (PowerProfiles.profile === p) return;
        pendingProfile = p;
        PowerProfiles.profile = p;
        verifyTimer.restart();
    }

    function checkDaemon() {
        daemonCheck.running = true;
    }

    Process {
        id: daemonCheck
        command: ["sh", "-c", "busctl --system status org.freedesktop.UPower.PowerProfiles >/dev/null 2>&1 || busctl --system status net.hadess.PowerProfiles >/dev/null 2>&1"]
        running: true
        onExited: (exitCode, exitStatus) => {
            root.daemonRunning = exitCode === 0;
            root.daemonChecked = true;
        }
    }

    Timer {
        id: verifyTimer
        interval: 800
        onTriggered: {
            root.switchFailed = root.pendingProfile !== -1 && PowerProfiles.profile !== root.pendingProfile;
            root.pendingProfile = -1;
        }
    }
}
