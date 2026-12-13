import Foundation
import IOBluetooth

/// Calls onChange when any Bluetooth device connects or disconnects (macOS posts these instantly), so battery levels can be re-read right away.
/// One physical event arrives as a burst of duplicates; the caller debounces.
final class BluetoothWatcher: NSObject {
    var onChange: (() -> Void)?
    private var connectNote: IOBluetoothUserNotification?

    func start() {
        connectNote = IOBluetoothDevice.register(forConnectNotifications: self, selector: #selector(connected(_:device:)))
        for d in (IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice]) ?? [] where d.isConnected() {
            d.register(forDisconnectNotification: self, selector: #selector(disconnected(_:device:)))
        }
    }
    @objc private func connected(_ n: IOBluetoothUserNotification, device: IOBluetoothDevice) {
        device.register(forDisconnectNotification: self, selector: #selector(disconnected(_:device:)))
        onChange?()
    }
    @objc private func disconnected(_ n: IOBluetoothUserNotification, device: IOBluetoothDevice) { onChange?() }
}
