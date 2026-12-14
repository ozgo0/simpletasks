// Draws the SimpleTasks app icon (decision #64) as a 1024×1024 PNG.
//   swift scripts/make-icon.swift <output.png>
// scripts/make-icon.sh turns it into Resources/AppIcon.icns.
import AppKit

let size = 1024
let out = CommandLine.arguments.dropFirst().first ?? "AppIcon-1024.png"

guard let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
) else { fatalError("no bitmap") }

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ctx = NSGraphicsContext.current!.cgContext

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

// macOS icon grid: an 824 pt rounded square centered on the 1024 canvas, with a soft drop shadow.
let tile = NSRect(x: 100, y: 100, width: 824, height: 824)
let tilePath = NSBezierPath(roundedRect: tile, xRadius: 185, yRadius: 185)

ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -12), blur: 28, color: NSColor.black.withAlphaComponent(0.35).cgColor)
color(0x3A3D42).setFill()
tilePath.fill()
ctx.restoreGState()

// Soft dark-grey gradient, lighter at the top.
NSGradient(starting: color(0x5A5E64), ending: color(0x2C2E32))!.draw(in: tilePath, angle: -90)

// Faint top highlight on the tile edge.
color(0xFFFFFF, 0.10).setStroke()
let rim = NSBezierPath(roundedRect: tile.insetBy(dx: 2, dy: 2), xRadius: 183, yRadius: 183)
rim.lineWidth = 4
rim.stroke()

// One card, like the one-line strip.
let card = NSRect(x: 192, y: 412, width: 640, height: 200)
let cardPath = NSBezierPath(roundedRect: card, xRadius: 48, yRadius: 48)
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -10), blur: 24, color: NSColor.black.withAlphaComponent(0.30).cgColor)
color(0xFFFFFF, 0.16).setFill()
cardPath.fill()
ctx.restoreGState()
color(0xFFFFFF, 0.22).setStroke()
cardPath.lineWidth = 3
cardPath.stroke()

// Empty checkbox.
let box = NSRect(x: card.minX + 60, y: card.midY - 50, width: 100, height: 100)
let boxPath = NSBezierPath(roundedRect: box, xRadius: 24, yRadius: 24)
boxPath.lineWidth = 16
color(0xFFFFFF, 0.92).setStroke()
boxPath.stroke()

// Short title line.
let line = NSRect(x: box.maxX + 56, y: card.midY - 17, width: 300, height: 34)
color(0xFFFFFF, 0.85).setFill()
NSBezierPath(roundedRect: line, xRadius: 17, yRadius: 17).fill()

NSGraphicsContext.restoreGraphicsState()

guard let png = rep.representation(using: .png, properties: [:]) else { fatalError("no png") }
try png.write(to: URL(fileURLWithPath: out))
print("Wrote \(out)")
