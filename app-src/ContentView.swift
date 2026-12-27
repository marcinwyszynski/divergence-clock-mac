import SwiftUI

/// The restore point bundled with the app (a copy of backup.json).
struct RestorePoint: Decodable {
    let taken: String
    let restore_commands: [String]

    static let bundled: RestorePoint? = {
        guard let url = Bundle.main.url(forResource: "restore", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(RestorePoint.self, from: data)
    }()

    var summary: String {
        var parts: [String] = []
        if restore_commands.contains(ClockCommand.showTime) { parts.append("time display") }
        if restore_commands.contains(ClockCommand.showDate) { parts.append("date display") }
        if restore_commands.contains(ClockCommand.standardLayout) { parts.append("standard layout") }
        if restore_commands.contains("SYNC_NOW") { parts.append("time set from this Mac") }
        if restore_commands.contains(ClockCommand.light(red: 0, green: 0, blue: 0)) { parts.append("light off") }
        let text = parts.joined(separator: ", ")
        return text.prefix(1).uppercased() + text.dropFirst()
    }

    var day: String { String(taken.prefix(10)) }
}

struct ContentView: View {
    @EnvironmentObject private var link: ClockLink

    /// Last display command sent from this app. The clock cannot report its own state.
    @AppStorage("lastMode") private var lastMode = ""
    @AppStorage("lightHue") private var hue = 0.07
    @AppStorage("lightSaturation") private var saturation = 0.85
    @AppStorage("lightIntensity") private var intensity = 0.6

    @Stored private var customDate = Date()
    @Stored private var rollStarted: Date?
    @Stored private var showLog = false
    @Stored private var showAdvanced = false
    @Stored private var confirmReboot = false
    @Stored private var raw = ""
    @Stored private var lastLightCommand = ""
    @Stored private var lastLightSent = Date.distantPast

    private var ready: Bool { link.status == .ready }

    var body: some View {
        VStack(spacing: 0) {
            header
            VStack(spacing: 14) {
                hero.frame(maxHeight: .infinity)
                Group {
                    modes
                    HStack(alignment: .top, spacing: 14) {
                        timeCard
                        lightCard
                    }
                    .fixedSize(horizontal: false, vertical: true)
                    restoreCard
                }
                .disabled(!ready)
                .opacity(ready ? 1 : 0.45)
            }
            .padding(.horizontal, 22)
            .padding(.bottom, 16)
            .frame(maxHeight: .infinity)
            footer
        }
        .frame(width: 720)
        .frame(maxHeight: .infinity)
        .ignoresSafeArea(.container, edges: .top)
        .background(
            ZStack {
                Theme.background
                RadialGradient(colors: [Theme.glow.opacity(0.10), .clear], center: .init(x: 0.5, y: 0.16), startRadius: 10, endRadius: 420)
            }
            .ignoresSafeArea()
        )
        .foregroundStyle(Theme.text)
        .animation(.easeOut(duration: 0.2), value: ready)
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 10) {
            Text("DIVERGENCE CLOCK")
                .font(.system(size: 12, weight: .semibold))
                .tracking(3)
                .foregroundStyle(Theme.dim)
            Spacer()
            statusPill
        }
        .padding(.leading, 82)
        .padding(.trailing, 14)
        .frame(height: 40)
    }

    private var statusPill: some View {
        let (color, label): (Color, String) = {
            switch link.status {
            case .ready: return (Theme.good, "Connected")
            case .searching: return (Theme.warn, "Looking for the clock…")
            case .connecting: return (Theme.warn, "Connecting…")
            case .starting: return (Theme.warn, "Starting Bluetooth…")
            case .bluetoothOff: return (Theme.bad, "Bluetooth is off")
            case .notAllowed: return (Theme.bad, "Bluetooth not allowed")
            case .unsupported: return (Theme.bad, "No Bluetooth on this Mac")
            }
        }()
        return HStack(spacing: 7) {
            Circle().fill(color).frame(width: 7, height: 7).shadow(color: color.opacity(0.8), radius: 4)
            Text(label).font(.system(size: 12, weight: .medium))
            if link.status == .notAllowed {
                Button("Open Settings") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Bluetooth") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .buttonStyle(.link)
                .font(.system(size: 12))
            } else if link.status == .searching || link.status == .connecting {
                Button { link.retry() } label: { Image(systemName: "arrow.clockwise") }
                    .buttonStyle(.plain)
                    .foregroundStyle(Theme.dim)
                    .help("Try again")
            }
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 5.5)
        .background(Capsule().fill(Color.white.opacity(0.06)))
        .overlay(Capsule().strokeBorder(Theme.line))
    }

    // MARK: Hero

    private var hero: some View {
        VStack(spacing: 9) {
            TimelineView(.periodic(from: .now, by: rollStarted == nil ? 1.0 : 0.07)) { context in
                TubeRow(text: tubeText(at: context.date))
            }
            Text("This Mac's time. The clock can't report what it is showing.")
                .font(.system(size: 11))
                .foregroundStyle(Theme.dim)
        }
        .padding(.top, 6)
        .padding(.bottom, 4)
    }

    /// HH.MM.SS, or a short digit roll right after "Rolling digits" is sent.
    private func tubeText(at date: Date) -> String {
        let c = Calendar.current.dateComponents([.hour, .minute, .second], from: date)
        let text = String(format: "%02d.%02d.%02d", c.hour ?? 0, c.minute ?? 0, c.second ?? 0)
        guard let start = rollStarted else { return text }
        let step = Int(date.timeIntervalSince(start) / 0.07)
        return String(text.enumerated().map { index, ch -> Character in
            guard let digit = ch.wholeNumberValue, step < 22 + index else { return ch }
            return Character(String((digit + 22 + index - step) % 10))
        })
    }

    // MARK: Display modes

    private var modes: some View {
        HStack(spacing: 12) {
            modeTile(id: "time", icon: "clock", title: "Time", detail: "Hours, minutes, seconds", command: ClockCommand.showTime)
            modeTile(id: "date", icon: "calendar", title: "Date", detail: "Today's date", command: ClockCommand.showDate)
            modeTile(id: "roll", icon: "arrow.triangle.2.circlepath", title: "Rolling digits", detail: "Digits roll in sequence", command: ClockCommand.rollingDigits)
        }
    }

    private func modeTile(id: String, icon: String, title: String, detail: String, command: String) -> some View {
        Button {
            send([command])
        } label: {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 20, weight: .light))
                    .foregroundStyle(lastMode == id ? Theme.filament : Theme.dim)
                    .frame(width: 26)
                VStack(alignment: .leading, spacing: 2) {
                    Text(title).font(.system(size: 14, weight: .semibold))
                    Text(detail).font(.system(size: 11)).foregroundStyle(Theme.dim).lineLimit(1)
                }
            }
        }
        .buttonStyle(TileButtonStyle(selected: lastMode == id))
        .help("Highlight shows the last mode sent from this app")
    }

    // MARK: Time

    private var timeCard: some View {
        Card(title: "Clock time") {
            Button {
                send(["SYNC_NOW"])
            } label: {
                Label("Sync to this Mac", systemImage: "arrow.triangle.2.circlepath.circle")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(GlowButtonStyle())

            Rectangle().fill(Theme.line).frame(height: 1)

            HStack(spacing: 8) {
                DateTimeField(date: $customDate)
                    .fixedSize()
                Spacer(minLength: 0)
                Button("Set") { send([ClockCommand.setTime(customDate)]) }
                    .buttonStyle(QuietButtonStyle())
            }
            Text("Set any date and time. The clock keeps counting from there.")
                .font(.system(size: 11))
                .foregroundStyle(Theme.dim)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: Base light

    private static let presets: [(name: String, hue: Double, saturation: Double)] = [
        ("Warm white", 0.08, 0.30), ("Amber", 0.07, 1), ("Red", 0, 1), ("Pink", 0.92, 0.75),
        ("Purple", 0.77, 1), ("Blue", 0.64, 1), ("Cyan", 0.5, 1), ("Green", 0.33, 1),
    ]

    private var lightCard: some View {
        let levels = lightChannels(hue: hue, saturation: saturation, intensity: intensity)
        return Card(title: "Base light") {
            HStack(alignment: .top, spacing: 16) {
                ColorWheel(hue: $hue, saturation: $saturation) { final in applyLight(final: final) }
                    .frame(width: 116, height: 116)
                VStack(alignment: .leading, spacing: 11) {
                    HStack(spacing: 7) {
                        Image(systemName: "sun.min").foregroundStyle(Theme.dim)
                        Slider(value: $intensity, in: 0.05...1) { editing in
                            if !editing { applyLight(final: true) }
                        }
                        .tint(Color(hue: hue, saturation: saturation, brightness: 1))
                        .controlSize(.small)
                        Image(systemName: "sun.max.fill").foregroundStyle(Theme.dim)
                    }
                    .font(.system(size: 12))
                    .onChange(of: intensity) { _, _ in applyLight(final: false) }

                    HStack(spacing: 6) {
                        ForEach(Self.presets, id: \.name) { preset in
                            Button {
                                hue = preset.hue
                                saturation = preset.saturation
                                applyLight(final: true)
                            } label: {
                                Circle()
                                    .fill(Color(hue: preset.hue, saturation: preset.saturation, brightness: 1))
                                    .frame(width: 17, height: 17)
                                    .overlay(Circle().strokeBorder(Color.white.opacity(0.25)))
                            }
                            .buttonStyle(.plain)
                            .help(preset.name)
                        }
                    }

                    HStack(spacing: 8) {
                        Button("Light on") { applyLight(final: true, force: true) }
                            .buttonStyle(QuietButtonStyle())
                        Button("Light off") {
                            lastLightCommand = ""
                            send([ClockCommand.light(red: 0, green: 0, blue: 0)])
                        }
                        .buttonStyle(QuietButtonStyle())
                    }
                }
            }
            Text(String(format: "Sent to the clock as you change it  ·  R %02d  G %02d  B %02d", levels.red, levels.green, levels.blue))
                .font(.system(size: 11))
                .foregroundStyle(Theme.dim)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Sends the current colour. While dragging, sends are spaced out and skipped if the clock is still busy.
    private func applyLight(final: Bool, force: Bool = false) {
        let levels = lightChannels(hue: hue, saturation: saturation, intensity: intensity)
        let command = ClockCommand.light(red: levels.red, green: levels.green, blue: levels.blue)
        if command == lastLightCommand && !force { return }
        if !final && (link.busy || Date().timeIntervalSince(lastLightSent) < 0.15) { return }
        lastLightCommand = command
        lastLightSent = Date()
        send([command])
    }

    // MARK: Restore

    private var restoreCard: some View {
        HStack(spacing: 14) {
            Image(systemName: "clock.arrow.circlepath")
                .font(.system(size: 22, weight: .light))
                .foregroundStyle(Theme.filament)
            VStack(alignment: .leading, spacing: 2) {
                Text("Back to how it was").font(.system(size: 14, weight: .semibold))
                if let point = RestorePoint.bundled {
                    Text(point.day.isEmpty ? "\(point.summary)." : "\(point.summary). Saved \(point.day).")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.dim)
                } else {
                    Text("No restore point is bundled with this app.")
                        .font(.system(size: 11))
                        .foregroundStyle(Theme.dim)
                }
            }
            Spacer()
            Button("Restore") {
                if let point = RestorePoint.bundled { send(point.restore_commands) }
            }
            .buttonStyle(QuietButtonStyle(tint: Theme.filament))
            .disabled(RestorePoint.bundled == nil)
        }
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.line))
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 10) {
            if link.busy { ProgressView().controlSize(.small).scaleEffect(0.7).frame(width: 14, height: 14) }
            lastActivity
            Spacer()
            Button("Advanced") { showAdvanced.toggle() }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.dim)
                .popover(isPresented: $showAdvanced, arrowEdge: .top) { advanced }
            Button("Log") { showLog.toggle() }
                .buttonStyle(.plain)
                .foregroundStyle(Theme.dim)
                .popover(isPresented: $showLog, arrowEdge: .top) { logList }
        }
        .font(.system(size: 11.5))
        .focusEffectDisabled()
        .padding(.horizontal, 22)
        .frame(height: 36)
        .background(Color.black.opacity(0.25))
        .overlay(Rectangle().fill(Theme.line).frame(height: 1), alignment: .top)
    }

    @ViewBuilder private var lastActivity: some View {
        if let line = link.log.last {
            HStack(spacing: 6) {
                switch line.kind {
                case .sent:
                    Image(systemName: line.acknowledged ? "checkmark.circle.fill" : "paperplane")
                        .foregroundStyle(line.acknowledged ? Theme.good : Theme.dim)
                    Text(line.acknowledged ? "Clock accepted \(line.text)" : "Sent \(line.text)…")
                case .received:
                    Image(systemName: "arrow.down.circle").foregroundStyle(Theme.dim)
                    Text("Clock says: \(line.text)")
                case .note:
                    Image(systemName: "info.circle").foregroundStyle(Theme.dim)
                    Text(line.text)
                case .problem:
                    Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(Theme.bad)
                    Text(line.text)
                }
            }
            .foregroundStyle(Theme.dim)
            .lineLimit(1)
        } else {
            Text("Nothing sent yet").foregroundStyle(Theme.dim)
        }
    }

    private var advanced: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Send a raw command").font(.system(size: 12, weight: .semibold))
            HStack(spacing: 8) {
                TextField("e.g. TIMT", text: $raw)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12, design: .monospaced))
                    .frame(width: 180)
                    .onSubmit(sendRaw)
                Button("Send", action: sendRaw).disabled(raw.trimmingCharacters(in: .whitespaces).isEmpty || !ready)
            }
            Divider()
            Button("Reboot the clock…", role: .destructive) { confirmReboot = true }
                .disabled(!ready)
                .confirmationDialog("Reboot the clock?", isPresented: $confirmReboot) {
                    Button("Reboot", role: .destructive) { send([ClockCommand.reboot]) }
                } message: {
                    Text("This sends the app's \"Divergence Reset\" command. It has not been tried on this clock.")
                }
        }
        .padding(16)
    }

    private var logList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 4) {
                    if link.log.isEmpty { Text("Nothing yet.").foregroundStyle(.secondary) }
                    ForEach(link.log) { line in
                        HStack(alignment: .firstTextBaseline, spacing: 8) {
                            Text(line.time, format: .dateTime.hour().minute().second())
                                .foregroundStyle(.secondary)
                            Text(tag(line)).foregroundStyle(tagColor(line)).frame(width: 22, alignment: .leading)
                            Text(line.text + (line.acknowledged ? "  ✓" : "")).textSelection(.enabled)
                        }
                        .id(line.id)
                    }
                }
                .font(.system(size: 11.5, design: .monospaced))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(14)
            }
            .frame(width: 420, height: 260)
            .onAppear { if let last = link.log.last { proxy.scrollTo(last.id, anchor: .bottom) } }
        }
    }

    private func tag(_ line: LogLine) -> String {
        switch line.kind {
        case .sent: return "TX"
        case .received: return "RX"
        case .note: return "··"
        case .problem: return "!!"
        }
    }

    private func tagColor(_ line: LogLine) -> Color {
        switch line.kind {
        case .sent: return Theme.filament
        case .received: return Theme.good
        case .note: return .secondary
        case .problem: return Theme.bad
        }
    }

    // MARK: Actions

    private func sendRaw() {
        let text = raw.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty, ready else { return }
        send([text])
        raw = ""
    }

    private func send(_ commands: [String]) {
        for command in commands {
            switch command {
            case ClockCommand.showTime: lastMode = "time"
            case ClockCommand.showDate: lastMode = "date"
            case ClockCommand.rollingDigits:
                lastMode = "roll"
                rollStarted = Date()
                DispatchQueue.main.asyncAfter(deadline: .now() + 2.3) { rollStarted = nil }
            default: break
            }
        }
        link.send(commands)
    }
}

/// Date and time field with seconds. SwiftUI's DatePicker has no seconds on macOS.
struct DateTimeField: NSViewRepresentable {
    @Binding var date: Date

    func makeNSView(context: Context) -> NSDatePicker {
        let picker = NSDatePicker()
        picker.datePickerStyle = .textFieldAndStepper
        picker.datePickerElements = [.yearMonthDay, .hourMinuteSecond]
        picker.dateValue = date
        picker.target = context.coordinator
        picker.action = #selector(Coordinator.changed(_:))
        return picker
    }

    func updateNSView(_ picker: NSDatePicker, context: Context) {
        if picker.dateValue != date { picker.dateValue = date }
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject {
        var parent: DateTimeField
        init(_ parent: DateTimeField) { self.parent = parent }
        @objc func changed(_ sender: NSDatePicker) { parent.date = sender.dateValue }
    }
}
