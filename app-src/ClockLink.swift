import CoreBluetooth
import Foundation

/// The clock's text commands, as recovered from the NEONWORKS Android app.
enum ClockCommand {
    static let showTime = "TIMT"
    // "TIMY" is the vendor app's "Date Display". On the clock this was developed against it
    // freezes the display until showTime is sent, so the app does not offer it.
    static let rollingDigits = "TIMR2"
    static let standardLayout = "TIMG1"
    static let reboot = "TIMRe"

    /// TIMS + YYMMDD + weekday (1 = Monday … 7 = Sunday) + HHMMSS.
    static func setTime(_ date: Date) -> String {
        let c = Calendar.current.dateComponents([.year, .month, .day, .weekday, .hour, .minute, .second], from: date)
        let weekday = c.weekday == 1 ? 7 : (c.weekday ?? 2) - 1
        return String(format: "TIMS%02d%02d%02d%d%02d%02d%02d",
                      (c.year ?? 2000) % 100, c.month ?? 1, c.day ?? 1, weekday,
                      c.hour ?? 0, c.minute ?? 0, c.second ?? 0)
    }

    /// TIML + three two-digit values, each 0…31, in the order red, blue, green.
    /// The Android app labels them R, G, B, but on the clock the middle value drives blue
    /// (seen on the owner's clock), which matches the app's own "RBG" hint text.
    static func light(red: Int, green: Int, blue: Int) -> String {
        func clamp(_ v: Int) -> Int { min(31, max(0, v)) }
        return String(format: "TIML%02d%02d%02d", clamp(red), clamp(blue), clamp(green))
    }

    /// The app sends the text followed by the same number of zero bytes.
    static func bytes(_ command: String) -> Data {
        let text = Data(command.utf8)
        return text + Data(count: text.count)
    }
}

struct LogLine: Identifiable, Equatable {
    enum Kind { case sent, received, note, problem }
    let id = UUID()
    let time = Date()
    let kind: Kind
    let text: String
    var acknowledged = false
}

final class ClockLink: NSObject, ObservableObject, CBCentralManagerDelegate, CBPeripheralDelegate {
    enum Status: Equatable { case starting, bluetoothOff, notAllowed, unsupported, searching, connecting, ready }

    @Published private(set) var status: Status = .starting
    @Published private(set) var log: [LogLine] = []
    @Published private(set) var busy = false

    private let serviceID = CBUUID(string: "FFF0")
    private let writeID = CBUUID(string: "FFF2")

    private var central: CBCentralManager!
    private var peripheral: CBPeripheral?
    private var writeChar: CBCharacteristic?
    private var incoming = Data()
    private var queue: [String] = []
    private var pumping = false
    private var ackCount = 0

    override init() {
        super.init()
        central = CBCentralManager(delegate: self, queue: .main)
    }

    // MARK: Sending

    /// Queues commands. "SYNC_NOW" becomes a set-time command at the moment it is sent.
    func send(_ commands: [String]) {
        queue.append(contentsOf: commands)
        pump()
    }

    private func pump() {
        guard !pumping else { return }
        pumping = true
        busy = true
        Task { @MainActor in
            while !self.queue.isEmpty {
                guard self.status == .ready, let clock = self.peripheral, let target = self.writeChar else {
                    self.add(.problem, "Not connected, so nothing was sent.")
                    self.queue.removeAll()
                    break
                }
                var command = self.queue.removeFirst()
                if command == "SYNC_NOW" { command = ClockCommand.setTime(Date()) }
                let before = self.ackCount
                clock.writeValue(ClockCommand.bytes(command), for: target, type: .withResponse)
                self.add(.sent, command)
                var waited = 0
                while self.ackCount == before && waited < 40 {
                    try? await Task.sleep(nanoseconds: 50_000_000)
                    waited += 1
                }
                if self.ackCount == before { self.add(.note, "No reply to \(command) within 2 seconds.") }
                try? await Task.sleep(nanoseconds: 250_000_000)
            }
            self.pumping = false
            self.busy = false
        }
    }

    private func add(_ kind: LogLine.Kind, _ text: String) {
        log.append(LogLine(kind: kind, text: text))
        if log.count > 300 { log.removeFirst(log.count - 300) }
    }

    // MARK: Finding and connecting

    func retry() {
        guard central.state == .poweredOn else { return }
        if let p = peripheral { central.cancelPeripheralConnection(p) }
        search()
    }

    private func search() {
        writeChar = nil
        if let existing = central.retrieveConnectedPeripherals(withServices: [serviceID]).first {
            attach(existing)
            return
        }
        status = .searching
        central.scanForPeripherals(withServices: [serviceID], options: nil)
    }

    private func attach(_ p: CBPeripheral) {
        central.stopScan()
        peripheral = p
        p.delegate = self
        status = .connecting
        central.connect(p, options: nil)
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn: search()
        case .poweredOff: writeChar = nil; status = .bluetoothOff
        case .unauthorized: status = .notAllowed
        case .unsupported: status = .unsupported
        default: status = .starting
        }
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        guard status == .searching else { return }
        attach(peripheral)
    }

    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        peripheral.discoverServices([serviceID])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: Error?) {
        add(.problem, "Could not connect: \(error?.localizedDescription ?? "unknown reason")")
        if central.state == .poweredOn { search() }
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: Error?) {
        writeChar = nil
        if status == .ready { add(.note, "Clock disconnected.") }
        if central.state == .poweredOn { search() }
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: Error?) {
        guard let service = peripheral.services?.first(where: { $0.uuid == serviceID }) else {
            add(.problem, "This device does not offer the clock service.")
            return
        }
        peripheral.discoverCharacteristics(nil, for: service)
    }

    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: Error?) {
        let all = service.characteristics ?? []
        guard let write = all.first(where: { $0.uuid == writeID }) else {
            add(.problem, "This device has no command channel (FFF2).")
            return
        }
        for c in all where c.properties.contains(.notify) || c.properties.contains(.indicate) {
            peripheral.setNotifyValue(true, for: c)
        }
        writeChar = write
        status = .ready
        add(.note, "Connected to \(peripheral.name ?? "the clock").")
    }

    func peripheral(_ peripheral: CBPeripheral, didWriteValueFor characteristic: CBCharacteristic, error: Error?) {
        if let error { add(.problem, "Write failed: \(error.localizedDescription)") }
    }

    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: Error?) {
        guard let value = characteristic.value else { return }
        incoming.append(value)
        while let newline = incoming.firstIndex(of: 0x0A) {
            let lineData = Data(incoming.prefix(upTo: newline))
            incoming = Data(incoming.suffix(from: incoming.index(after: newline)))
            let line = String(decoding: lineData, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
            handle(line)
        }
        if incoming.count > 512 { incoming.removeAll() }
    }

    private func handle(_ line: String) {
        if line.isEmpty || line.contains("DS18B20") { return }  // the clock repeats this sensor error constantly
        if line == "RIM:OK" {
            ackCount += 1
            if let i = log.lastIndex(where: { $0.kind == .sent && !$0.acknowledged }) {
                log[i].acknowledged = true
            }
            return
        }
        add(.received, line)
    }
}
