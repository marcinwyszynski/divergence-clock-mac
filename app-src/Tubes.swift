import SwiftUI

/// One nixie tube. `symbol` is a digit, "." for the separator dot, or " " for an unlit tube.
struct Tube: View {
    let symbol: Character

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                glass
                if symbol.isNumber {
                    Text(String(symbol))
                        .font(.system(size: 50, weight: .thin, design: .rounded))
                        .foregroundStyle(LinearGradient(colors: [Theme.filament, Theme.glow], startPoint: .top, endPoint: .bottom))
                        .shadow(color: Theme.glow.opacity(0.95), radius: 5)
                        .shadow(color: Theme.glow.opacity(0.55), radius: 16)
                        .offset(y: 5)
                } else if symbol == "." {
                    Circle()
                        .fill(Theme.filament)
                        .frame(width: 7, height: 7)
                        .shadow(color: Theme.glow, radius: 5)
                        .shadow(color: Theme.glow.opacity(0.6), radius: 12)
                        .offset(x: 12, y: 30)
                }
            }
            .frame(width: 54, height: 98)
            base
        }
    }

    private var glass: some View {
        let shape = UnevenRoundedRectangle(topLeadingRadius: 25, bottomLeadingRadius: 7, bottomTrailingRadius: 7, topTrailingRadius: 25, style: .continuous)
        return ZStack {
            shape.fill(LinearGradient(colors: [Color.white.opacity(0.09), Color.white.opacity(0.02)], startPoint: .topLeading, endPoint: .bottomTrailing))
            if symbol.isNumber {
                shape.fill(RadialGradient(colors: [Theme.glow.opacity(0.30), .clear], center: .center, startRadius: 2, endRadius: 52))
            }
            shape.strokeBorder(LinearGradient(colors: [Color.white.opacity(0.38), Color.white.opacity(0.10)], startPoint: .top, endPoint: .bottom), lineWidth: 1)
            // highlight streak down the left side of the glass
            Capsule()
                .fill(LinearGradient(colors: [Color.white.opacity(0.30), .clear], startPoint: .top, endPoint: .bottom))
                .frame(width: 3, height: 52)
                .offset(x: -17, y: -12)
        }
    }

    private var base: some View {
        RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(LinearGradient(colors: [Color(white: 0.62), Color(white: 0.30), Color(white: 0.50)], startPoint: .leading, endPoint: .trailing))
            .frame(width: 46, height: 11)
            .overlay(Rectangle().fill(Color.black.opacity(0.25)).frame(height: 1), alignment: .top)
    }
}

/// Eight tubes on a wooden plinth, like the real clock.
struct TubeRow: View {
    let text: String

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 9) {
                ForEach(Array(text.enumerated()), id: \.offset) { _, ch in Tube(symbol: ch) }
            }
            RoundedRectangle(cornerRadius: 7, style: .continuous)
                .fill(LinearGradient(colors: [Color(red: 0.30, green: 0.19, blue: 0.13), Color(red: 0.15, green: 0.09, blue: 0.06)], startPoint: .top, endPoint: .bottom))
                .frame(width: 54 * 8 + 9 * 7 + 34, height: 16)
                .overlay(
                    Text("NEONWORKS")
                        .font(.system(size: 6.5, weight: .bold))
                        .tracking(1.2)
                        .foregroundStyle(Color.black.opacity(0.75))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(RoundedRectangle(cornerRadius: 1.5).fill(Color(red: 0.80, green: 0.62, blue: 0.28)))
                )
        }
    }
}
