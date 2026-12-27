import SwiftUI

/// The base light as the clock receives it: three channels, 0…31 each.
struct LEDLight: Equatable {
    var red = 0, green = 0, blue = 0

    static let off = LEDLight()
    var isOff: Bool { red == 0 && green == 0 && blue == 0 }

    /// How bright one channel looks. The clock dims by switching the LED on and off, which is
    /// linear in power, while the eye is not: low settings look brighter than their number suggests.
    private func level(_ value: Int) -> Double { value <= 0 ? 0 : pow(Double(min(value, 31)) / 31, 0.5) }

    /// The three emitters inside one RGB LED. They sit side by side, so mixed colours never blend
    /// fully: yellow shows a red and a green edge, as it does on the real clock.
    var dies: [(color: Color, level: Double, shift: CGFloat)] {
        [
            (Color(red: 1.0, green: 0.07, blue: 0.02), level(red), -0.24),
            (Color(red: 0.10, green: 1.0, blue: 0.16), level(green), 0.0),
            (Color(red: 0.07, green: 0.20, blue: 1.0), level(blue), 0.24),
        ]
    }

    /// The three emitters added together, for surfaces far enough away to mix them.
    var mixed: Color {
        let r = level(red), g = level(green), b = level(blue)
        return Color(red: min(1, r + 0.10 * g + 0.07 * b), green: min(1, 0.07 * r + g + 0.20 * b), blue: min(1, 0.02 * r + 0.16 * g + b))
    }

    var strength: Double { max(level(red), level(green), level(blue)) }
}

/// The clock as it stands on the shelf: eight tubes on the base, with the base light underneath.
/// `text` holds eight symbols: a digit, "." for a separator tube, or " " for an unlit one.
struct ClockFace: View {
    let text: String
    let light: LEDLight

    static let minHeight: CGFloat = 226

    // Measured on the art, as fractions of each picture.
    private enum Fit {
        static let baseAspect: CGFloat = 175.0 / 1499.0
        static let tubeAspect: CGFloat = 806.0 / 360.0          // height over width
        static let zone: ClosedRange<CGFloat> = (140.0 / 1499.0)...(1360.0 / 1499.0)  // where tubes stand, across the base
        static let standY: CGFloat = 45.0 / 175.0               // collar bottoms, down the base picture
        static let plateBack: CGFloat = 22.0 / 175.0
        static let plateFront: CGFloat = 59.0 / 175.0
        static let plateInset: CGFloat = 60.0 / 1499.0
        static let mesh = CGRect(x: 0.189, y: 0.315, width: 0.619, height: 0.537)
        static let collarTop: CGFloat = 0.86
        static let glass = CGRect(x: 0.119, y: 0.136, width: 0.762, height: 0.724)
    }

    var body: some View {
        Canvas { context, size in
            draw(&context, size: size)
        }
        .frame(minHeight: Self.minHeight, maxHeight: .infinity)
    }

    private func draw(_ context: inout GraphicsContext, size: CGSize) {
        let tube = context.resolve(Art.tube)
        let mesh = context.resolve(Art.mesh)
        let base = context.resolve(Art.base)
        let symbols = Array(text)
        let count = CGFloat(max(symbols.count, 1))

        // The bay the clock stands in: opaque and nearly black, so additive drawing works.
        let bounds = CGRect(origin: .zero, size: size)
        context.fill(Path(bounds), with: .linearGradient(
            Gradient(colors: [Color(white: 0.030), Color(white: 0.012)]),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))

        let baseWidth = size.width - 20
        let baseHeight = baseWidth * Fit.baseAspect
        let zoneWidth = baseWidth * (Fit.zone.upperBound - Fit.zone.lowerBound)
        let gapShare: CGFloat = 0.12
        let tubeWidth = zoneWidth / (count + (count - 1) * gapShare)
        let tubeHeight = tubeWidth * Fit.tubeAspect
        // The clock sits a little below the middle of the bay, however tall the bay is.
        let clockHeight = tubeHeight + baseHeight * (1 - Fit.standY)
        let top = max(14, (size.height - clockHeight) * 0.62)
        let baseRect = CGRect(x: 10, y: top + tubeHeight - baseHeight * Fit.standY, width: baseWidth, height: baseHeight)
        let zoneLeft = baseRect.minX + baseWidth * Fit.zone.lowerBound
        let standY = baseRect.minY + baseHeight * Fit.standY
        let lit = symbols.contains { $0.isNumber || $0 == "." }

        // Warm light the lit tubes throw on the wall behind.
        if lit {
            glow(&context, at: CGPoint(x: size.width / 2, y: standY - tubeHeight * 0.45), radius: size.width * 0.52,
                 color: Theme.glow, alpha: 0.13, squash: 0.42)
        }
        if !light.isOff {
            glow(&context, at: CGPoint(x: size.width / 2, y: standY), radius: size.width * 0.50,
                 color: light.mixed, alpha: 0.16 * light.strength, squash: 0.22)
        }

        var additive = context
        additive.blendMode = .screen
        additive.draw(base, in: baseRect)

        // Edge-lit acrylic plate: the whole top takes a little colour and the front edge shines.
        if !light.isOff {
            let left = baseRect.minX + baseWidth * Fit.plateInset
            let right = baseRect.maxX - baseWidth * Fit.plateInset
            let back = baseRect.minY + baseHeight * Fit.plateBack
            let front = baseRect.minY + baseHeight * Fit.plateFront
            var plate = context
            plate.blendMode = .plusLighter
            var surface = Path()
            surface.move(to: CGPoint(x: left + 14, y: back))
            surface.addLine(to: CGPoint(x: right - 14, y: back))
            surface.addLine(to: CGPoint(x: right, y: front))
            surface.addLine(to: CGPoint(x: left, y: front))
            surface.closeSubpath()
            plate.fill(surface, with: .color(light.mixed.opacity(0.10 * light.strength)))
            let edge = Path(CGRect(x: left, y: front - 0.5, width: right - left, height: 1.6))
            plate.drawLayer { layer in
                layer.addFilter(.blur(radius: 3.5))
                layer.fill(Path(CGRect(x: left, y: front - 2, width: right - left, height: 5)), with: .color(light.mixed.opacity(0.75 * light.strength)))
            }
            plate.fill(edge, with: .color(light.mixed.opacity(0.85 * light.strength)))
        }

        for (index, symbol) in symbols.enumerated() {
            let x = zoneLeft + CGFloat(index) * tubeWidth * (1 + gapShare)
            let rect = CGRect(x: x, y: standY - tubeHeight, width: tubeWidth, height: tubeHeight)
            drawTube(&context, in: rect, symbol: symbol, tube: tube, mesh: mesh)
        }
    }

    private func drawTube(_ context: inout GraphicsContext, in rect: CGRect, symbol: Character,
                          tube: GraphicsContext.ResolvedImage, mesh: GraphicsContext.ResolvedImage) {
        func point(_ fx: CGFloat, _ fy: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + rect.width * fx, y: rect.minY + rect.height * fy)
        }
        func area(_ f: CGRect) -> CGRect {
            CGRect(x: rect.minX + rect.width * f.minX, y: rect.minY + rect.height * f.minY,
                   width: rect.width * f.width, height: rect.height * f.height)
        }
        let meshRect = area(Fit.mesh)
        let collarY = rect.minY + rect.height * Fit.collarTop

        // Base light: three emitters under the tube, a little apart from each other.
        if !light.isOff {
            for die in light.dies where die.level > 0 {
                let centre = CGPoint(x: rect.midX + rect.width * die.shift, y: collarY + rect.height * 0.02)
                glow(&context, at: centre, radius: rect.width * 0.80, color: die.color, alpha: 0.36 * die.level, squash: 0.80)
                // pool of light on the plate around the collar
                glow(&context, at: CGPoint(x: centre.x, y: rect.maxY), radius: rect.width * 0.70, color: die.color,
                     alpha: 0.55 * die.level, squash: 0.22)
            }
        }

        // The lit cathode.
        if let digit = symbol.wholeNumberValue {
            glow(&context, at: CGPoint(x: meshRect.midX, y: meshRect.midY), radius: rect.width * 0.78,
                 color: Theme.glow, alpha: 0.42, squash: 1.35)
            let height = meshRect.height * 0.80 / 0.714      // the numeral fills 0.714 of its cell
            let width = height * Art.digitAspect
            var additive = context
            additive.blendMode = .screen
            additive.draw(context.resolve(Art.digits[digit]),
                          in: CGRect(x: meshRect.midX - width / 2, y: meshRect.midY - height / 2, width: width, height: height))
            context.draw(mesh, in: rect)                       // mesh wires in front of the glow
        } else if symbol == "." {
            let dot = point(0.66, 0.795)
            glow(&context, at: dot, radius: rect.width * 0.30, color: Theme.glow, alpha: 0.55)
            glow(&context, at: dot, radius: rect.width * 0.085, color: Color(red: 1, green: 0.86, blue: 0.62), alpha: 1)
            context.draw(mesh, in: rect)
        }

        var glass = context
        glass.blendMode = .screen
        glass.draw(tube, in: rect)

        // The glass and the collar pick up the colours around them.
        if symbol.isNumber {
            // strongest around the numeral, only a trace on the collar
            tint(&context, tube: tube, in: rect, color: Theme.glow, alpha: 0.55, fade: [
                (0.08, 0), (0.50, 1), (0.80, 1), (Fit.collarTop, 0.30), (1, 0.22),
            ])
        }
        if !light.isOff {
            // strongest where the glass meets the collar
            tint(&context, tube: tube, in: rect, color: light.mixed, alpha: 0.55 * light.strength, fade: [
                (0.50, 0), (Fit.collarTop - 0.02, 1), (Fit.collarTop + 0.02, 0.65), (1, 0.80),
            ])
        }
    }

    /// Soft round light, added to what is already there.
    private func glow(_ context: inout GraphicsContext, at centre: CGPoint, radius: CGFloat, color: Color,
                      alpha: Double, squash: CGFloat = 1) {
        var layer = context
        layer.blendMode = .plusLighter
        layer.translateBy(x: centre.x, y: centre.y)
        layer.scaleBy(x: 1, y: squash)
        let gradient = Gradient(stops: [
            .init(color: color.opacity(alpha), location: 0),
            .init(color: color.opacity(alpha * 0.42), location: 0.35),
            .init(color: color.opacity(alpha * 0.10), location: 0.72),
            .init(color: color.opacity(0), location: 1),
        ])
        layer.fill(Path(ellipseIn: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2)),
                   with: .radialGradient(gradient, center: .zero, startRadius: 0, endRadius: radius))
    }

    /// Draws the tube again in one colour on top of itself. `fade` lists how strong the colour is
    /// at points down the tube (0 is the top, 1 the bottom).
    private func tint(_ context: inout GraphicsContext, tube: GraphicsContext.ResolvedImage, in rect: CGRect,
                      color: Color, alpha: Double, fade: [(CGFloat, Double)]) {
        let stops = fade.map { Gradient.Stop(color: .white.opacity($0.1), location: $0.0) }
        var layer = context
        layer.blendMode = .plusLighter
        layer.opacity = alpha
        layer.drawLayer { inner in
            inner.clipToLayer { mask in
                mask.fill(Path(rect), with: .linearGradient(
                    Gradient(stops: stops), startPoint: CGPoint(x: rect.midX, y: rect.minY), endPoint: CGPoint(x: rect.midX, y: rect.maxY)))
            }
            inner.addFilter(.colorMultiply(color))
            inner.draw(tube, in: rect)
        }
    }
}
