import SwiftUI

/// Worn instrument-panel look: painted steel, bakelite buttons, amber lamps.
enum Theme {
    static let background = Color(red: 0.070, green: 0.068, blue: 0.060)
    static let line = Color.white.opacity(0.07)
    static let text = Color(red: 0.93, green: 0.87, blue: 0.73)
    static let dim = Color(red: 0.66, green: 0.61, blue: 0.49)
    static let glow = Color(red: 1.0, green: 0.50, blue: 0.13)
    static let filament = Color(red: 1.0, green: 0.74, blue: 0.36)
    static let good = Color(red: 0.60, green: 0.90, blue: 0.42)
    static let warn = Color(red: 1.0, green: 0.72, blue: 0.25)
    static let bad = Color(red: 1.0, green: 0.36, blue: 0.26)

    /// Stencilled panel lettering.
    static func label(_ size: CGFloat) -> Font { .custom("DINCondensed-Bold", size: size) }
    /// Readouts and small print.
    static func mono(_ size: CGFloat, bold: Bool = false) -> Font {
        .system(size: size, weight: bold ? .semibold : .regular, design: .monospaced)
    }
}

/// A slotted screw head. `turn` varies the slot so they do not all line up.
struct Screw: View {
    var turn: Double = 0.3
    var body: some View {
        Circle()
            .fill(RadialGradient(colors: [Color(white: 0.62), Color(white: 0.22)], center: .init(x: 0.35, y: 0.30), startRadius: 0, endRadius: 6))
            .overlay(Circle().strokeBorder(Color.black.opacity(0.65), lineWidth: 0.75))
            .overlay(Rectangle().fill(Color.black.opacity(0.70)).frame(width: 5.5, height: 1).rotationEffect(.radians(turn)))
            .frame(width: 7.5, height: 7.5)
            .shadow(color: .black.opacity(0.6), radius: 1, y: 0.5)
    }
}

/// A steel plate bolted to the panel.
struct Plate: ViewModifier {
    var radius: CGFloat = 7
    var screws = true

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: radius, style: .continuous)
        return content
            .background(
                ZStack {
                    shape.fill(Color.black.opacity(0.42))
                    shape.fill(LinearGradient(colors: [Color.white.opacity(0.055), .clear, Color.black.opacity(0.20)], startPoint: .top, endPoint: .bottom))
                }
                .shadow(color: .black.opacity(0.60), radius: 5, y: 3)
            )
            .overlay(shape.strokeBorder(
                LinearGradient(colors: [Color.white.opacity(0.17), Color.white.opacity(0.03), Color.black.opacity(0.60)], startPoint: .top, endPoint: .bottom),
                lineWidth: 1))
            .overlay {
                if screws {
                    ZStack {
                        Screw(turn: 0.5).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        Screw(turn: 2.1).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        Screw(turn: 1.2).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                        Screw(turn: 2.8).frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    }
                    .padding(6)
                    .allowsHitTesting(false)
                }
            }
    }
}

extension View {
    func plate(radius: CGFloat = 7, screws: Bool = true) -> some View { modifier(Plate(radius: radius, screws: screws)) }

    /// Lettering that looks pressed into the metal.
    func stamped() -> some View {
        shadow(color: .black.opacity(0.85), radius: 0, y: 1).shadow(color: .white.opacity(0.05), radius: 0, y: -0.5)
    }
}

struct Card<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Text(title.uppercased())
                    .font(Theme.label(14))
                    .tracking(2.4)
                    .foregroundStyle(Theme.dim)
                    .stamped()
                    .fixedSize()
                Rectangle().fill(Color.black.opacity(0.55)).frame(height: 1)
                    .overlay(Rectangle().fill(Color.white.opacity(0.06)).frame(height: 1).offset(y: 1))
            }
            .padding(.top, 2)
            content
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .plate()
    }
}

/// A small jewel lamp.
struct Lamp: View {
    var color: Color
    var on: Bool
    var size: CGFloat = 12

    var body: some View {
        Circle()
            .fill(on ? color : color.opacity(0.30))
            .overlay(Circle().fill(RadialGradient(colors: [.white.opacity(on ? 0.85 : 0.25), .white.opacity(0)],
                                                  center: .init(x: 0.36, y: 0.30), startRadius: 0, endRadius: size * 0.42)))
            .overlay(Circle().fill(RadialGradient(colors: [.clear, .black.opacity(0.45)], center: .center, startRadius: size * 0.25, endRadius: size * 0.55)))
            .background(Circle().fill(Color.black))
            .overlay(Circle().strokeBorder(Color.black.opacity(0.75), lineWidth: 1))
            .overlay(Circle().strokeBorder(Color.white.opacity(0.14), lineWidth: 0.5).padding(-1.5))
            .frame(width: size, height: size)
            .shadow(color: on ? color.opacity(0.9) : .clear, radius: size * 0.45)
            .shadow(color: on ? color.opacity(0.45) : .clear, radius: size * 1.1)
    }
}

/// Amber backlit button for the main action in a card.
struct GlowButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        return configuration.label
            .font(Theme.label(16))
            .tracking(1.8)
            .textCase(.uppercase)
            .foregroundStyle(Color.black.opacity(0.82))
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 7)
            .background(shape.fill(LinearGradient(colors: [Theme.filament, Theme.glow, Color(red: 0.80, green: 0.33, blue: 0.06)], startPoint: .top, endPoint: .bottom)))
            .overlay(shape.strokeBorder(LinearGradient(colors: [Color.white.opacity(0.55), Color.black.opacity(0.55)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
            .overlay(shape.strokeBorder(Color.black.opacity(0.85), lineWidth: 1).padding(-1))
            .shadow(color: Theme.glow.opacity(enabled ? (configuration.isPressed ? 0.25 : 0.50) : 0), radius: configuration.isPressed ? 3 : 10)
            .brightness(configuration.isPressed ? -0.10 : 0)
            .contentShape(Rectangle())
    }
}

/// Bakelite button for secondary actions.
struct QuietButtonStyle: ButtonStyle {
    var tint: Color = Theme.text
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 5, style: .continuous)
        return configuration.label
            .font(Theme.label(15))
            .tracking(1.3)
            .textCase(.uppercase)
            .lineLimit(1)
            .fixedSize()
            .foregroundStyle(tint)
            .padding(.horizontal, 11)
            .padding(.top, 9)
            .padding(.bottom, 6)
            .background(shape.fill(LinearGradient(
                colors: configuration.isPressed ? [Color(white: 0.07), Color(white: 0.12)] : [Color(white: 0.20), Color(white: 0.09)],
                startPoint: .top, endPoint: .bottom)))
            .overlay(shape.strokeBorder(LinearGradient(colors: [Color.white.opacity(0.22), Color.black.opacity(0.50)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
            .overlay(shape.strokeBorder(Color.black.opacity(0.85), lineWidth: 1).padding(-1))
            .shadow(color: .black.opacity(0.5), radius: 2, y: configuration.isPressed ? 0 : 1.5)
            .contentShape(Rectangle())
    }
}

/// Large push button with a lamp, used for the display modes.
struct TileButtonStyle: ButtonStyle {
    var selected: Bool
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        return configuration.label
            .padding(.horizontal, 16)
            .padding(.vertical, 13)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(shape.fill(LinearGradient(
                colors: configuration.isPressed ? [Color(white: 0.06), Color(white: 0.11)] : [Color(white: 0.19), Color(white: 0.08)],
                startPoint: .top, endPoint: .bottom)).opacity(0.92))
            .background(shape.fill(Theme.glow.opacity(selected ? 0.25 : 0)).blur(radius: 10))
            .overlay(shape.strokeBorder(LinearGradient(colors: [Color.white.opacity(0.22), Color.black.opacity(0.55)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
            .overlay(shape.strokeBorder(selected ? Theme.glow.opacity(0.55) : Color.black.opacity(0.85), lineWidth: 1).padding(-1))
            .shadow(color: .black.opacity(0.55), radius: 4, y: configuration.isPressed ? 1 : 3)
            .offset(y: configuration.isPressed ? 1 : 0)
            .contentShape(Rectangle())
    }
}

/// A slider cut into the panel: a groove, a lit run and a metal knob.
struct GrooveSlider: View {
    @Binding var value: Double
    var range: ClosedRange<Double>
    var tint: Color
    /// Called with true while dragging and false when the drag ends.
    var editing: (Bool) -> Void = { _ in }

    var body: some View {
        GeometryReader { geo in
            let knob: CGFloat = 17
            let span = max(1, geo.size.width - knob)
            let share = CGFloat((value - range.lowerBound) / (range.upperBound - range.lowerBound))
            ZStack(alignment: .leading) {
                Capsule().fill(Color.black.opacity(0.70)).frame(height: 7)
                    .overlay(Capsule().strokeBorder(LinearGradient(colors: [Color.black.opacity(0.9), Color.white.opacity(0.14)], startPoint: .top, endPoint: .bottom), lineWidth: 1))
                Capsule().fill(tint).frame(width: knob / 2 + span * share - 2, height: 3).padding(.leading, 2)
                    .shadow(color: tint.opacity(0.9), radius: 3)
                Circle()
                    .fill(RadialGradient(colors: [Color(white: 0.88), Color(white: 0.42), Color(white: 0.24)], center: .init(x: 0.36, y: 0.30), startRadius: 0, endRadius: 13))
                    .overlay(Circle().strokeBorder(Color.black.opacity(0.75), lineWidth: 1))
                    .overlay(Circle().fill(Color.black.opacity(0.35)).frame(width: 4, height: 4))
                    .frame(width: knob, height: knob)
                    .shadow(color: .black.opacity(0.65), radius: 2, y: 1.5)
                    .offset(x: span * share)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        let x = min(max(0, drag.location.x - knob / 2), span)
                        value = range.lowerBound + Double(x / span) * (range.upperBound - range.lowerBound)
                        editing(true)
                    }
                    .onEnded { _ in editing(false) }
            )
        }
        .frame(height: 20)
        .accessibilityElement()
        .accessibilityLabel("Intensity")
        .accessibilityValue("\(Int((value * 100).rounded())) percent")
        .accessibilityAdjustableAction { direction in
            let step = (range.upperBound - range.lowerBound) / 20
            value = min(range.upperBound, max(range.lowerBound, value + (direction == .increment ? step : -step)))
            editing(false)
        }
    }
}

/// `@State` is a macro in the macOS 27 SDK and its plugin ships only with Xcode.
/// Naming the underlying property wrapper through an alias builds with the Command Line Tools alone.
typealias Stored<Value> = SwiftUI.State<Value>
