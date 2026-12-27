import SwiftUI

/// Hue around the circle, saturation from the centre (white) to the edge (pure colour).
struct ColorWheel: View {
    @Binding var hue: Double         // 0…1
    @Binding var saturation: Double  // 0…1
    /// Called while dragging (false) and when the drag ends (true).
    var changed: (Bool) -> Void

    var body: some View {
        GeometryReader { geo in
            let radius = min(geo.size.width, geo.size.height) / 2
            let angle = hue * 2 * .pi
            ZStack {
                Circle().fill(AngularGradient(
                    gradient: Gradient(colors: (0...12).map { Color(hue: Double($0) / 12, saturation: 1, brightness: 1) }),
                    center: .center))
                Circle().fill(RadialGradient(colors: [.white, .white.opacity(0)], center: .center, startRadius: 0, endRadius: radius))
                Circle().strokeBorder(Color.white.opacity(0.18))
                Circle()
                    .fill(Color(hue: hue, saturation: saturation, brightness: 1))
                    .frame(width: 16, height: 16)
                    .overlay(Circle().strokeBorder(Color.white, lineWidth: 2))
                    .shadow(color: .black.opacity(0.5), radius: 2, y: 1)
                    .offset(x: cos(angle) * saturation * (radius - 8), y: sin(angle) * saturation * (radius - 8))
            }
            .frame(width: radius * 2, height: radius * 2)
            .contentShape(Circle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let dx = value.location.x - radius, dy = value.location.y - radius
                        var turn = atan2(dy, dx) / (2 * .pi)
                        if turn < 0 { turn += 1 }
                        hue = turn
                        saturation = min(1, sqrt(dx * dx + dy * dy) / (radius - 8))
                        changed(false)
                    }
                    .onEnded { _ in changed(true) }
            )
        }
        .aspectRatio(1, contentMode: .fit)
    }
}

/// Turns a hue, saturation and intensity into the clock's three 0…31 channel values.
func lightChannels(hue: Double, saturation: Double, intensity: Double) -> (red: Int, green: Int, blue: Int) {
    let h = (hue - floor(hue)) * 6
    let sector = Int(h) % 6
    let f = h - floor(h)
    let p = 1 - saturation, q = 1 - saturation * f, t = 1 - saturation * (1 - f)
    let rgb: (Double, Double, Double)
    switch sector {
    case 0: rgb = (1, t, p)
    case 1: rgb = (q, 1, p)
    case 2: rgb = (p, 1, t)
    case 3: rgb = (p, q, 1)
    case 4: rgb = (t, p, 1)
    default: rgb = (1, p, q)
    }
    func level(_ v: Double) -> Int { min(31, max(0, Int((v * intensity * 31).rounded()))) }
    return (level(rgb.0), level(rgb.1), level(rgb.2))
}
