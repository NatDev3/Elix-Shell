//@ pragma UseQApplication
import QtQuick
import Quickshell
import "modules/bar"
import "modules/launcher"
import "modules/powermenu"
import "modules/notifications"
import "modules/popouts"
import "modules/popouts/media" as MediaPopouts
import "modules/screenshot"

ShellRoot {
    Bar {}
    Launcher {}
    PowerMenu {}
    Notifications {}
    NotificationCenter {}
    VolumePopout {}
    WifiPopout {}
    BluetoothPopout {}
    PowerPopout {}
    TrayMenuPopup {}
    MediaPopouts.MediaPopout {}
    CalendarPopout {}
    ScreenshotOverlay {}
}
