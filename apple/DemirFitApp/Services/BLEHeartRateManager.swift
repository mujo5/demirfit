import CoreBluetooth
import DemirFitCore
import Foundation

public struct DiscoveredHRDevice: Identifiable, Hashable {
    public let id: UUID
    public let name: String
    public let rssi: Int
}

@MainActor
public final class BLEHeartRateManager: NSObject, ObservableObject {
    public static let shared = BLEHeartRateManager()

    nonisolated private static let heartRateServiceUUID = CBUUID(string: "180D")
    nonisolated private static let heartRateMeasurementUUID = CBUUID(string: "2A37")

    private var central: CBCentralManager?
    private var peripheralsById: [UUID: CBPeripheral] = [:]
    private var activePeripheral: CBPeripheral?

    @Published public var isScanning = false
    @Published public var discoveredDevices: [DiscoveredHRDevice] = []
    @Published public var connectedDeviceName: String?
    @Published public var liveHeartRateBpm: Int?
    @Published public var statusTR: String = "Hazır"

    private override init() {
        super.init()
    }

    private func ensureCentral() -> CBCentralManager {
        if let central { return central }
        let mgr = CBCentralManager(delegate: self, queue: nil)
        central = mgr
        return mgr
    }

    public func startScanning() {
        discoveredDevices.removeAll()
        let mgr = ensureCentral()
        if mgr.state == .poweredOn {
            isScanning = true
            statusTR = "BLE nabız sensörü aranıyor…"
            mgr.scanForPeripherals(withServices: [Self.heartRateServiceUUID], options: [CBCentralManagerScanOptionAllowDuplicatesKey: false])
        } else {
            statusTR = "Bluetooth açılıyor…"
        }
    }

    public func stopScanning() {
        central?.stopScan()
        isScanning = false
        if connectedDeviceName == nil {
            statusTR = discoveredDevices.isEmpty ? "Sensör bulunamadı" : "\(discoveredDevices.count) sensör bulundu"
        }
    }

    public func connect(deviceId: UUID) {
        guard let peripheral = peripheralsById[deviceId] else { return }
        stopScanning()
        activePeripheral = peripheral
        peripheral.delegate = self
        statusTR = "Bağlanıyor…"
        ensureCentral().connect(peripheral, options: nil)
    }

    public func disconnect() {
        if let activePeripheral {
            central?.cancelPeripheralConnection(activePeripheral)
        }
        activePeripheral = nil
        connectedDeviceName = nil
        liveHeartRateBpm = nil
        statusTR = "Bağlantı kesildi"
    }
}

extension BLEHeartRateManager: CBCentralManagerDelegate {
    nonisolated public func centralManagerDidUpdateState(_ central: CBCentralManager) {
        let state = central.state
        Task { @MainActor in
            switch state {
            case .poweredOn:
                if self.statusTR == "Bluetooth açılıyor…" {
                    self.startScanning()
                }
            case .poweredOff:
                self.isScanning = false
                self.statusTR = "Bluetooth kapalı"
            case .unauthorized:
                self.isScanning = false
                self.statusTR = "Bluetooth izni verilmedi"
            default:
                self.statusTR = "Bluetooth kullanılamıyor"
            }
        }
    }

    nonisolated public func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let id = peripheral.identifier
        let name = peripheral.name ?? (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? "BLE Nabız Sensörü"
        let rssi = RSSI.intValue
        Task { @MainActor in
            self.peripheralsById[id] = peripheral
            let item = DiscoveredHRDevice(id: id, name: name, rssi: rssi)
            if let idx = self.discoveredDevices.firstIndex(where: { $0.id == id }) {
                self.discoveredDevices[idx] = item
            } else {
                self.discoveredDevices.append(item)
            }
        }
    }

    nonisolated public func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        let name = peripheral.name ?? "BLE Nabız Sensörü"
        Task { @MainActor in
            self.connectedDeviceName = name
            self.statusTR = "Bağlı: \(name)"
            peripheral.discoverServices([Self.heartRateServiceUUID])
        }
    }

    nonisolated public func centralManager(
        _ central: CBCentralManager,
        didDisconnectPeripheral peripheral: CBPeripheral,
        error: Error?
    ) {
        Task { @MainActor in
            self.activePeripheral = nil
            self.connectedDeviceName = nil
            self.liveHeartRateBpm = nil
            self.statusTR = "Sensör bağlantısı kesildi"
        }
    }
}

extension BLEHeartRateManager: CBPeripheralDelegate {
    nonisolated public func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let services = peripheral.services else { return }
        for service in services where service.uuid == Self.heartRateServiceUUID {
            peripheral.discoverCharacteristics([Self.heartRateMeasurementUUID], for: service)
        }
    }

    nonisolated public func peripheral(
        _ peripheral: CBPeripheral,
        didDiscoverCharacteristicsFor service: CBService,
        error: Error?
    ) {
        guard let chars = service.characteristics else { return }
        for ch in chars where ch.uuid == Self.heartRateMeasurementUUID {
            peripheral.setNotifyValue(true, for: ch)
        }
    }

    nonisolated public func peripheral(
        _ peripheral: CBPeripheral,
        didUpdateValueFor characteristic: CBCharacteristic,
        error: Error?
    ) {
        guard characteristic.uuid == Self.heartRateMeasurementUUID,
              let data = characteristic.value else { return }
        let bytes = [UInt8](data)
        if let bpm = BLEHeartRateParser.parseHeartRateMeasurement(bytes) {
            Task { @MainActor in
                self.liveHeartRateBpm = bpm
            }
        }
    }
}
