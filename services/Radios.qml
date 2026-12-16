pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Networking
import Quickshell.Bluetooth

Singleton {
    id: root

    readonly property var bluetoothAdapter: Bluetooth.defaultAdapter
    readonly property bool airplaneMode: !Networking.wifiEnabled
        && (!root.bluetoothAdapter || !root.bluetoothAdapter.enabled)
    property bool previousWifiEnabled: true
    property bool previousBluetoothEnabled: true

    function toggleAirplaneMode(): void {
        if (root.airplaneMode) {
            Networking.wifiEnabled = root.previousWifiEnabled;
            if (root.bluetoothAdapter)
                root.bluetoothAdapter.enabled = root.previousBluetoothEnabled;
            return;
        }

        root.previousWifiEnabled = Networking.wifiEnabled;
        root.previousBluetoothEnabled = root.bluetoothAdapter?.enabled ?? false;
        Networking.wifiEnabled = false;
        if (root.bluetoothAdapter)
            root.bluetoothAdapter.enabled = false;
    }
}
