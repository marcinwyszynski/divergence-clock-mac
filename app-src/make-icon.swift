// Draws the app icon: one lit nixie tube on a dark tile. Usage: swift make-icon.swift out.png
import AppKit

let size = 1024
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

let glow = NSColor(red: 1.0, green: 0.48, blue: 0.14, alpha: 1)
let filament = NSColor(red: 1.0, green: 0.76, blue: 0.45, alpha: 1)

// tile
let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
NSGradient(colors: [NSColor(red: 0.20, green: 0.13, blue: 0.10, alpha: 1), NSColor(red: 0.05, green: 0.04, blue: 0.04, alpha: 1)])!
    .draw(in: tile, angle: -90)
tile.addClip()
NSGradient(colors: [glow.withAlphaComponent(0.45), glow.withAlphaComponent(0)])!
    .draw(fromCenter: NSPoint(x: 512, y: 520), radius: 0, toCenter: NSPoint(x: 512, y: 520), radius: 430, options: [])

// wooden plinth and metal collar
let plinth = NSBezierPath(roundedRect: NSRect(x: 250, y: 190, width: 524, height: 70), xRadius: 26, yRadius: 26)
NSGradient(colors: [NSColor(red: 0.36, green: 0.22, blue: 0.14, alpha: 1), NSColor(red: 0.17, green: 0.10, blue: 0.07, alpha: 1)])!
    .draw(in: plinth, angle: -90)
let collar = NSBezierPath(roundedRect: NSRect(x: 382, y: 255, width: 260, height: 54), xRadius: 12, yRadius: 12)
NSGradient(colors: [NSColor(white: 0.70, alpha: 1), NSColor(white: 0.30, alpha: 1), NSColor(white: 0.55, alpha: 1)])!
    .draw(in: collar, angle: 0)

// glass tube with a domed top
let tube = NSBezierPath()
tube.move(to: NSPoint(x: 372, y: 305))
tube.line(to: NSPoint(x: 372, y: 690))
tube.curve(to: NSPoint(x: 512, y: 830), controlPoint1: NSPoint(x: 372, y: 770), controlPoint2: NSPoint(x: 432, y: 830))
tube.curve(to: NSPoint(x: 652, y: 690), controlPoint1: NSPoint(x: 592, y: 830), controlPoint2: NSPoint(x: 652, y: 770))
tube.line(to: NSPoint(x: 652, y: 305))
tube.close()
NSGradient(colors: [NSColor(white: 1, alpha: 0.13), NSColor(white: 1, alpha: 0.03)])!.draw(in: tube, angle: -60)
NSGradient(colors: [glow.withAlphaComponent(0.50), glow.withAlphaComponent(0)])!
    .draw(fromCenter: NSPoint(x: 512, y: 540), radius: 0, toCenter: NSPoint(x: 512, y: 540), radius: 230, options: [])
NSColor(white: 1, alpha: 0.42).setStroke()
tube.lineWidth = 9
tube.stroke()

// highlight streak
let streak = NSBezierPath(roundedRect: NSRect(x: 402, y: 520, width: 16, height: 200), xRadius: 8, yRadius: 8)
NSGradient(colors: [NSColor(white: 1, alpha: 0.0), NSColor(white: 1, alpha: 0.38)])!.draw(in: streak, angle: 90)

// lit digit
let shadow = NSShadow()
shadow.shadowColor = glow
shadow.shadowBlurRadius = 46
let digit = NSAttributedString(string: "8", attributes: [
    .font: NSFont.systemFont(ofSize: 330, weight: .thin),
    .foregroundColor: filament,
    .shadow: shadow,
])
let box = digit.size()
for _ in 0..<2 { digit.draw(at: NSPoint(x: 512 - box.width / 2, y: 545 - box.height / 2)) }

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
