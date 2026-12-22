// Draws the GreenMax logo and writes assets/logo.png and assets/GreenMax.icns.
// Run from the project folder: swift tools/make_icon.swift

import Cocoa

func draw(_ px: Int) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8,
                               samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.scaleBy(x: CGFloat(px) / 1024, y: CGFloat(px) / 1024)

    func color(_ hex: Int) -> NSColor {
        NSColor(deviceRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
                blue: CGFloat(hex & 255) / 255, alpha: 1)
    }

    // Tile
    let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
    NSGradient(starting: color(0x0B3D2E), ending: color(0x17715A))!.draw(in: tile, angle: 90)

    // Small window growing into a big one: outline behind, solid pane in front
    let big = NSBezierPath(roundedRect: NSRect(x: 232, y: 264, width: 560, height: 496), xRadius: 64, yRadius: 64)
    big.lineWidth = 36
    color(0x8FF0B5).setStroke()
    big.stroke()
    color(0x3DDC84).setFill()
    NSBezierPath(roundedRect: NSRect(x: 296, y: 328, width: 236, height: 200), xRadius: 36, yRadius: 36).fill()

    // Arrow from the small pane to the far corner
    let arrow = NSBezierPath()
    arrow.lineWidth = 52
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    arrow.move(to: NSPoint(x: 560, y: 546))
    arrow.line(to: NSPoint(x: 694, y: 666))
    arrow.move(to: NSPoint(x: 566, y: 668))
    arrow.line(to: NSPoint(x: 696, y: 668))
    arrow.line(to: NSPoint(x: 696, y: 538))
    NSColor.white.setStroke()
    arrow.stroke()

    NSGraphicsContext.restoreGraphicsState()
    return rep
}

func write(_ px: Int, _ path: String) throws {
    try draw(px).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

let set = NSTemporaryDirectory() + "GreenMax.iconset"
try? FileManager.default.removeItem(atPath: set)
try FileManager.default.createDirectory(atPath: set, withIntermediateDirectories: true)
for s in [16, 32, 128, 256, 512] {
    try write(s, "\(set)/icon_\(s)x\(s).png")
    try write(s * 2, "\(set)/icon_\(s)x\(s)@2x.png")
}
try write(512, "assets/logo.png")
let p = Process()
p.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
p.arguments = ["-c", "icns", set, "-o", "assets/GreenMax.icns"]
try p.run()
p.waitUntilExit()
try? FileManager.default.removeItem(atPath: set)
exit(p.terminationStatus)
