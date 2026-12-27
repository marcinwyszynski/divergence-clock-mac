import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var link: ClockLink

    /// Last display command sent from this app. The clock cannot report its own state.
    @AppStorage("lastMode") private var lastMode = ""
    @AppStorage("lightHue") private var hue = 0.07
    @AppStorage("lightSaturation") private var saturation = 0.85
    @AppStorage("lightIntensity") private var intensity = 0.6
    /// 1 when the last light command from this app switched the light on, 0 when it switched it off.
    @AppStorage("lightOn") private var lightOn = -1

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
                hero
                HStack(alignment: .top, spacing: 14) {
                    VStack(spacing: 14) {
                        modeTile(id: "time", title: "Time", detail: "Hours, minutes, seconds", command: ClockCommand.showTime)
                        timeCard
                    }
                    VStack(spacing: 14) {
                        modeTile(id: "roll", title: "Rolling digits", detail: "Digits roll in sequence", command: ClockCommand.rollingDigits)
                        lightCard
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .disabled(!ready)
                .opacity(ready ? 1 : 0.45)
            }
            .padding(.horizontal, 18)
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
                Art.panel.resizable().aspectRatio(contentMode: .fill)
                LinearGradient(colors: [Color.black.opacity(0.30), Color.black.opacity(0.52)], startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [Theme.glow.opacity(0.10), .clear], center: .init(x: 0.5, y: 0.22), startRadius: 10, endRadius: 460)
            }
            .ignoresSafeArea()
        )
        .foregroundStyle(Theme.text)
        .focusEffectDisabled()
        .animation(.easeOut(duration: 0.2), value: ready)
    }

    // MARK: Header

    private var header: some View {
        HStack(spacing: 10) {
            Text("DIVERGENCE CLOCK")
                .font(Theme.label(17))
                .tracking(4.5)
                .foregroundStyle(Theme.dim)
                .stamped()
                .padding(.top, 4)
            Spacer()
            statusPill
        }
        .padding(.leading, 82)
        .padding(.trailing, 18)
        .frame(height: 44)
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
        return HStack(spacing: 8) {
            Lamp(color: color, on: true, size: 9)
            Text(label.uppercased()).font(Theme.mono(10.5, bold: true)).tracking(1.2).foregroundStyle(Theme.text)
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
        .padding(.vertical, 6)
        .background(RoundedRectangle(cornerRadius: 4).fill(Color.black.opacity(0.55)))
        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(LinearGradient(colors: [Color.black.opacity(0.9), Color.white.opacity(0.12)], startPoint: .top, endPoint: .bottom)))
    }

    // MARK: Hero

    private var hero: some View {
        let bay = RoundedRectangle(cornerRadius: 9, style: .continuous)
        return VStack(spacing: 8) {
            TimelineView(.periodic(from: .now, by: rollStarted == nil ? 1.0 : 0.07)) { context in
                ClockFace(text: tubeText(at: context.date), light: previewLight)
            }
            .clipShape(bay)
            // recessed into the panel: dark lip at the top, a catch of light at the bottom
            .overlay(bay.strokeBorder(LinearGradient(colors: [Color.black.opacity(0.95), Color.white.opacity(0.16)], startPoint: .top, endPoint: .bottom), lineWidth: 1.5))
            .overlay(bay.stroke(Color.black.opacity(0.55), lineWidth: 6).blur(radius: 5).clipShape(bay))
            .shadow(color: .white.opacity(0.05), radius: 0, y: 1)
            Text("This Mac's time and the light last sent from here. The clock can't report what it is showing.")
                .font(Theme.mono(10))
                .foregroundStyle(Theme.dim)
        }
    }

    /// The base light as last sent from this app, in the coarse steps the clock uses.
    private var previewLight: LEDLight {
        // Before anything was sent: assume it is on if the light controls were ever used.
        let on = lightOn == -1 ? UserDefaults.standard.object(forKey: "lightHue") != nil : lightOn == 1
        guard on else { return .off }
        let levels = lightChannels(hue: hue, saturation: saturation, intensity: intensity)
        return LEDLight(red: levels.red, green: levels.green, blue: levels.blue)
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

    private func modeTile(id: String, title: String, detail: String, command: String) -> some View {
        Button {
            send([command])
        } label: {
            HStack(spacing: 14) {
                Lamp(color: Theme.glow, on: lastMode == id, size: 13)
                VStack(alignment: .leading, spacing: 1) {
                    Text(title.uppercased())
                        .font(Theme.label(19))
                        .tracking(2)
                        .foregroundStyle(lastMode == id ? Theme.filament : Theme.text)
                        .padding(.top, 3)
                    Text(detail).font(Theme.mono(10)).foregroundStyle(Theme.dim).lineLimit(1)
                }
            }
        }
        .buttonStyle(TileButtonStyle(selected: lastMode == id))
        .help("The lamp shows the last mode sent from this app")
    }

    // MARK: Time

    private var timeCard: some View {
        Card(title: "Clock time") {
            Button {
                send(["SYNC_NOW"])
            } label: {
                Text("Sync to this Mac").frame(maxWidth: .infinity)
            }
            .buttonStyle(GlowButtonStyle())

            HStack(spacing: 8) {
                DateTimeField(date: $customDate)
                    .fixedSize()
                    .padding(.horizontal, 6)
                    .padding(.vertical, 5)
                    .background(RoundedRectangle(cornerRadius: 4).fill(Color.black.opacity(0.55)))
                    .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(LinearGradient(colors: [Color.black.opacity(0.9), Color.white.opacity(0.12)], startPoint: .top, endPoint: .bottom)))
                Spacer(minLength: 0)
                Button("Set") { send([ClockCommand.setTime(customDate)]) }
                    .buttonStyle(QuietButtonStyle())
            }
            Text("Set any date and time. The clock keeps counting from there.")
                .font(Theme.mono(10))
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
            HStack(alignment: .top, spacing: 14) {
                ColorWheel(hue: $hue, saturation: $saturation) { final in applyLight(final: final) }
                    .frame(width: 100, height: 100)
                    .padding(4)
                    .background(Circle().fill(Color.black.opacity(0.65)))
                    .overlay(Circle().strokeBorder(AngularGradient(colors: [Color(white: 0.55), Color(white: 0.16), Color(white: 0.45), Color(white: 0.14), Color(white: 0.55)], center: .center), lineWidth: 3))
                    .shadow(color: .black.opacity(0.6), radius: 3, y: 2)
                VStack(alignment: .leading, spacing: 11) {
                    HStack(spacing: 7) {
                        Image(systemName: "sun.min").foregroundStyle(Theme.dim)
                        GrooveSlider(value: $intensity, range: 0.05...1, tint: Color(hue: hue, saturation: saturation, brightness: 1)) { editing in
                            if !editing { applyLight(final: true) }
                        }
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
                                Lamp(color: Color(hue: preset.hue, saturation: preset.saturation, brightness: 1), on: true, size: 16)
                            }
                            .buttonStyle(.plain)
                            .help(preset.name)
                        }
                    }

                    HStack(spacing: 8) {
                        Button("Light on") { applyLight(final: true, force: true) }
                            .buttonStyle(QuietButtonStyle())
                        Button("Light off") {
                            lightOn = 0
                            lastLightCommand = ""
                            send([ClockCommand.light(red: 0, green: 0, blue: 0)])
                        }
                        .buttonStyle(QuietButtonStyle())
                    }
                }
            }
            Text(String(format: "Sent as you change it · R %02d  G %02d  B %02d", levels.red, levels.green, levels.blue))
                .font(Theme.mono(10))
                .foregroundStyle(Theme.dim)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    /// Sends the current colour. While dragging, sends are spaced out and skipped if the clock is still busy.
    private func applyLight(final: Bool, force: Bool = false) {
        let levels = lightChannels(hue: hue, saturation: saturation, intensity: intensity)
        let command = ClockCommand.light(red: levels.red, green: levels.green, blue: levels.blue)
        lightOn = 1
        if command == lastLightCommand && !force { return }
        if !final && (link.busy || Date().timeIntervalSince(lastLightSent) < 0.15) { return }
        lastLightCommand = command
        lastLightSent = Date()
        send([command])
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 10) {
            if link.busy { ProgressView().controlSize(.small).scaleEffect(0.7).frame(width: 14, height: 14) }
            lastActivity
            Spacer()
            Button("ADVANCED") { showAdvanced.toggle() }
                .buttonStyle(.plain)
                .font(Theme.label(13.5))
                .tracking(1.8)
                .foregroundStyle(Theme.dim)
                .popover(isPresented: $showAdvanced, arrowEdge: .top) { advanced }
            Button("LOG") { showLog.toggle() }
                .buttonStyle(.plain)
                .font(Theme.label(13.5))
                .tracking(1.8)
                .foregroundStyle(Theme.dim)
                .popover(isPresented: $showLog, arrowEdge: .top) { logList }
        }
        .font(Theme.mono(10.5))
        .focusEffectDisabled()
        .padding(.horizontal, 20)
        .frame(height: 34)
        .background(Color.black.opacity(0.50))
        .overlay(Rectangle().fill(Color.black.opacity(0.8)).frame(height: 1), alignment: .top)
        .overlay(Rectangle().fill(Color.white.opacity(0.07)).frame(height: 1).offset(y: 1), alignment: .top)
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
