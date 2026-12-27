import SwiftUI

/// Pictures bundled with the app (see app-src/art). The tube, digits and base sit on pure black
/// and are drawn with additive blending, so black counts as transparent.
enum Art {
    static let tube = image("tube", "jpg")
    static let mesh = image("mesh", "png")
    static let base = image("base", "jpg")
    static let panel = image("panel", "jpg")

    /// The ten glowing numerals, cut from one strip.
    static let digits: [Image] = {
        guard let strip = nsImage("digits", "jpg")?.cgImage(forProposedRect: nil, context: nil, hints: nil) else {
            return Array(repeating: Image(nsImage: NSImage()), count: 10)
        }
        let cell = strip.width / 10
        return (0..<10).map { index in
            let rect = CGRect(x: index * cell, y: 0, width: cell, height: strip.height)
            guard let piece = strip.cropping(to: rect) else { return Image(nsImage: NSImage()) }
            return Image(decorative: piece, scale: 1).interpolation(.high)
        }
    }()

    /// Width of one numeral cell divided by its height.
    static let digitAspect: CGFloat = 265.0 / 420.0

    private static func nsImage(_ name: String, _ ext: String) -> NSImage? {
        guard let url = Bundle.main.url(forResource: name, withExtension: ext) else { return nil }
        return NSImage(contentsOf: url)
    }

    private static func image(_ name: String, _ ext: String) -> Image {
        Image(nsImage: nsImage(name, ext) ?? NSImage()).interpolation(.high)
    }
}
