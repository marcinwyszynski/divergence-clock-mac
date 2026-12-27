import SwiftUI

enum Theme {
    static let background = Color(red: 0.075, green: 0.063, blue: 0.059)
    static let card = Color(red: 0.118, green: 0.102, blue: 0.094)
    static let line = Color.white.opacity(0.07)
    static let text = Color(red: 0.96, green: 0.93, blue: 0.90)
    static let dim = Color(red: 0.62, green: 0.57, blue: 0.53)
    static let glow = Color(red: 1.0, green: 0.48, blue: 0.14)
    static let filament = Color(red: 1.0, green: 0.72, blue: 0.38)
    static let good = Color(red: 0.45, green: 0.85, blue: 0.55)
    static let warn = Color(red: 1.0, green: 0.75, blue: 0.30)
    static let bad = Color(red: 1.0, green: 0.42, blue: 0.38)
}

struct Card<Content: View>: View {
    let title: String
    @ViewBuilder var content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title.uppercased())
                .font(.system(size: 10.5, weight: .semibold))
                .tracking(1.6)
                .foregroundStyle(Theme.dim)
            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.card))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Theme.line))
    }
}

/// Filled orange button for the main action in a card.
struct GlowButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .semibold))
            .foregroundStyle(Color.black.opacity(0.85))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(LinearGradient(colors: [Theme.filament, Theme.glow], startPoint: .top, endPoint: .bottom))
            )
            .shadow(color: Theme.glow.opacity(enabled ? 0.45 : 0), radius: configuration.isPressed ? 3 : 9)
            .opacity(configuration.isPressed ? 0.8 : 1)
            .contentShape(Rectangle())
    }
}

/// Outlined button for secondary actions.
struct QuietButtonStyle: ButtonStyle {
    var tint: Color = Theme.text
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(tint)
            .padding(.horizontal, 13)
            .padding(.vertical, 7.5)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.white.opacity(configuration.isPressed ? 0.12 : 0.06))
            )
            .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Color.white.opacity(0.10)))
            .contentShape(Rectangle())
    }
}

/// Large tile used for the display modes.
struct TileButtonStyle: ButtonStyle {
    var selected: Bool
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(selected ? Theme.glow.opacity(0.13) : Color.white.opacity(configuration.isPressed ? 0.09 : 0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .strokeBorder(selected ? Theme.glow.opacity(0.75) : Color.white.opacity(0.09), lineWidth: selected ? 1.5 : 1)
            )
            .shadow(color: selected ? Theme.glow.opacity(0.25) : .clear, radius: 12)
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .contentShape(Rectangle())
    }
}

/// `@State` is a macro in the macOS 27 SDK and its plugin ships only with Xcode.
/// Naming the underlying property wrapper through an alias builds with the Command Line Tools alone.
typealias Stored<Value> = SwiftUI.State<Value>
