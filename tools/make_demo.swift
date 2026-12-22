// Draws the README animation: an illustrated desktop, not a screen recording.
// Run from the project folder: swiftc -O -o build/make_demo tools/make_demo.swift && build/make_demo
// Pass a folder as an argument to also save a few still frames there.

import Cocoa
import ImageIO
import UniformTypeIdentifiers

let W: CGFloat = 960, H: CGFloat = 640, fps = 20.0, duration = 13.0

func rgb(_ hex: Int, _ a: CGFloat = 1) -> NSColor {
    NSColor(deviceRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: a)
}
func ease(_ t: Double, _ a: Double, _ b: Double) -> CGFloat {
    let x = min(max((t - a) / (b - a), 0), 1)
    return CGFloat(x * x * (3 - 2 * x))
}
func mix(_ a: CGFloat, _ b: CGFloat, _ p: CGFloat) -> CGFloat { a + (b - a) * p }
func mix(_ a: NSRect, _ b: NSRect, _ p: CGFloat) -> NSRect {
    NSRect(x: mix(a.minX, b.minX, p), y: mix(a.minY, b.minY, p), width: mix(a.width, b.width, p), height: mix(a.height, b.height, p))
}
func mix(_ a: NSPoint, _ b: NSPoint, _ p: CGFloat) -> NSPoint { NSPoint(x: mix(a.x, b.x, p), y: mix(a.y, b.y, p)) }
func box(_ r: NSRect, _ radius: CGFloat, _ c: NSColor) {
    c.setFill()
    NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius).fill()
}
func dot(_ p: NSPoint, _ r: CGFloat, _ c: NSColor) {
    c.setFill()
    NSBezierPath(ovalIn: NSRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)).fill()
}

// Layout (origin at top left)
let screen = NSRect(x: 48, y: 82, width: 864, height: 540)
let menuH: CGFloat = 24, dockH: CGFloat = 50
let usable = NSRect(x: screen.minX, y: screen.minY + menuH, width: screen.width, height: screen.height - menuH - dockH - 6)
let normal = NSRect(x: 176, y: 160, width: 470, height: 310)
let second = NSRect(x: 520, y: 236, width: 310, height: 220)
let dockColors = [0x5B8DEF, 0xF2A65A, 0x3DDC84, 0xE56B8C, 0x9B7EDE, 0x57C4C9]
let dock = NSRect(x: screen.midX - 150, y: screen.maxY - dockH - 4, width: 300, height: dockH)
func dockIcon(_ i: Int) -> NSRect { NSRect(x: dock.minX + 11 + CGFloat(i) * 47.5, y: dock.minY + 7, width: 36, height: 36) }
func greenButton(_ w: NSRect) -> NSPoint { NSPoint(x: w.minX + 54, y: w.minY + 16) }

func window(_ r: NSRect, accent: NSColor, sidebar: Bool, lights: CGFloat, radius: CGFloat) {
    NSGraphicsContext.saveGraphicsState()
    for i in 1...4 { box(r.insetBy(dx: -CGFloat(i) * 2, dy: -CGFloat(i) * 2), radius + 4, rgb(0x000000, 0.05)) }
    NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius).addClip()
    rgb(0xFFFFFF).setFill(); r.fill()
    rgb(0xE9ECEF).setFill(); NSRect(x: r.minX, y: r.minY, width: r.width, height: 32).fill()
    box(NSRect(x: r.midX - 45, y: r.minY + 12, width: 90, height: 8), 4, rgb(0xC3C9CF))
    if lights > 0 {
        for (i, c) in [0xFF6159, 0xFFBD2E, 0x28C941].enumerated() {
            dot(NSPoint(x: r.minX + 18 + CGFloat(i) * 18, y: r.minY + 16), 6, rgb(c, lights))
        }
    }
    var x = r.minX + 20
    if sidebar {
        rgb(0xF4F6F8).setFill(); NSRect(x: r.minX, y: r.minY + 32, width: 110, height: r.height).fill()
        for i in 0..<5 { box(NSRect(x: r.minX + 16, y: r.minY + 52 + CGFloat(i) * 24, width: i == 1 ? 76 : 62, height: 9), 4.5, i == 1 ? accent : rgb(0xCFD5DB)) }
        x = r.minX + 132
    }
    let w = r.maxX - x - 22
    box(NSRect(x: x, y: r.minY + 52, width: w * 0.45, height: 15), 7, rgb(0x4A5560))
    box(NSRect(x: x, y: r.minY + 82, width: w, height: 92), 8, accent.withAlphaComponent(0.28))
    for (i, f) in [1, 0.93, 0.97, 0.6, 0.98, 0.9, 0.95, 0.4].enumerated() {
        box(NSRect(x: x, y: r.minY + 192 + CGFloat(i) * 20, width: w * f, height: 8), 4, rgb(0xD5DADF))
    }
    NSGraphicsContext.restoreGraphicsState()
}

func cursor(_ p: NSPoint) {
    let c = NSBezierPath()
    c.move(to: p)
    for (x, y) in [(0.0, 20.0), (4.8, 15.6), (8.2, 23.2), (11.8, 21.6), (8.5, 14.2), (14.8, 13.8)] {
        c.line(to: NSPoint(x: p.x + x, y: p.y + y))
    }
    c.close()
    c.lineJoinStyle = .round
    c.lineWidth = 3
    rgb(0xFFFFFF).setStroke(); c.stroke()
    rgb(0x111111).setFill(); c.fill()
}
func ripple(_ p: NSPoint, _ t: Double, _ at: Double) {
    guard t >= at, t < at + 0.35 else { return }
    let q = CGFloat((t - at) / 0.35)
    let o = NSBezierPath(ovalIn: NSRect(x: p.x - 8 - 16 * q, y: p.y - 8 - 16 * q, width: 16 + 32 * q, height: 16 + 32 * q))
    o.lineWidth = 3
    rgb(0x1E9E57, 1 - q).setStroke(); o.stroke()
}
func caption(_ tag: String, _ tagColor: NSColor, _ text: String) {
    let tagText = NSAttributedString(string: tag, attributes: [.font: NSFont.systemFont(ofSize: 17, weight: .bold), .foregroundColor: rgb(0x0E1613)])
    let body = NSAttributedString(string: text, attributes: [.font: NSFont.systemFont(ofSize: 21, weight: .medium), .foregroundColor: rgb(0xFFFFFF)])
    let pill = NSRect(x: 48, y: 25, width: tagText.size().width + 26, height: 34)
    box(pill, 17, tagColor)
    tagText.draw(at: NSPoint(x: pill.minX + 13, y: pill.midY - tagText.size().height / 2))
    body.draw(at: NSPoint(x: pill.maxX + 16, y: pill.midY - body.size().height / 2))
}

func desktop(menu: CGFloat, _ windows: () -> Void) {
    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(roundedRect: screen, xRadius: 14, yRadius: 14).addClip()
    rgb(0x2F6F73).setFill(); screen.fill()
    dot(NSPoint(x: 800, y: 180), 210, rgb(0x3A8585))
    dot(NSPoint(x: 160, y: 620), 260, rgb(0x275E66))
    windows()
    if menu > 0 {
        let y = screen.minY - menuH * (1 - menu)
        rgb(0xF3F5F6).setFill(); NSRect(x: screen.minX, y: y, width: screen.width, height: menuH).fill()
        dot(NSPoint(x: screen.minX + 20, y: y + 12), 5, rgb(0x4A5560))
        for (i, w) in [44, 28, 30, 36].enumerated() { box(NSRect(x: screen.minX + 40 + CGFloat(i) * 56, y: y + 8, width: CGFloat(w), height: 8), 4, rgb(0x8C969F)) }
        box(NSRect(x: screen.maxX - 62, y: y + 8, width: 46, height: 8), 4, rgb(0x8C969F))
        let off = (dockH + 10) * (1 - menu)
        box(dock.offsetBy(dx: 0, dy: off), 14, rgb(0xDCE6E6))
        for (i, c) in dockColors.enumerated() { box(dockIcon(i).offsetBy(dx: 0, dy: off), 9, rgb(c)) }
    }
    NSGraphicsContext.restoreGraphicsState()
}

let blue = rgb(0x5B8DEF), pink = rgb(0xE56B8C)
let rest = NSPoint(x: 560, y: 520)

/// macOS on its own: the green button enters full screen.
func before(_ t: Double) {
    let p = ease(t, 1.7, 2.2)
    let r = mix(normal, screen, p)
    desktop(menu: 1 - p) { window(r, accent: blue, sidebar: true, lights: 1 - p, radius: mix(10, 0, p)) }
    let g = greenButton(normal)
    ripple(g, t, 1.5)
    cursor(mix(rest, g, ease(t, 0.7, 1.4)))
    caption("Without GreenMax", rgb(0xF2A65A), t < 1.9 ? "Click the green button…" : "It takes over the whole screen")
}

/// With GreenMax: fill, open another app on top, restore.
func after(_ t: Double) {
    let p = ease(t, 1.5, 1.9) - ease(t, 6.7, 7.1)
    let r = mix(normal, usable, p)
    let pop = ease(t, 4.0, 4.3)
    let firstOnTop = t >= 6.6
    func a() { window(r, accent: blue, sidebar: true, lights: 1, radius: mix(10, 0, p)) }
    func b() {
        guard pop > 0 else { return }
        window(second.insetBy(dx: second.width * 0.1 * (1 - pop), dy: second.height * 0.1 * (1 - pop)), accent: pink, sidebar: false, lights: 1, radius: 10)
    }
    desktop(menu: 1) { if firstOnTop { b(); a() } else { a(); b() } }
    let g1 = greenButton(normal), g2 = greenButton(usable)
    let icon = NSPoint(x: dockIcon(3).midX, y: dockIcon(3).midY)
    ripple(g1, t, 1.3); ripple(icon, t, 3.8); ripple(g2, t, 6.4)
    var c = mix(rest, g1, ease(t, 0.5, 1.2))
    c = mix(c, icon, ease(t, 2.9, 3.6))
    c = mix(c, g2, ease(t, 5.5, 6.2))
    cursor(c)
    let text = t < 1.7 ? "Click the green button…"
        : t < 3.7 ? "The window fills the screen"
        : t < 6.3 ? "Other apps can still open on top" : "Click again to restore it"
    caption("With GreenMax", rgb(0x3DDC84), text)
}

func render(_ t: Double) -> NSBitmapImageRep {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W), pixelsHigh: Int(H), bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: Int(W) * 4, bitsPerPixel: 32)!
    let cg = NSGraphicsContext(bitmapImageRep: rep)!.cgContext
    cg.translateBy(x: 0, y: H); cg.scaleBy(x: 1, y: -1)
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: true)
    rgb(0x0E1613).setFill(); NSRect(x: 0, y: 0, width: W, height: H).fill()
    let cut = 4.2
    if t < cut { before(t) } else { after(t - cut) }
    NSGraphicsContext.restoreGraphicsState()
    return rep
}

// Merge identical frames so still moments cost nothing.
var frames: [(rep: NSBitmapImageRep, delay: Double)] = []
let bytes = Int(W) * Int(H) * 4
for i in 0..<Int(duration * fps) {
    autoreleasepool {
        let rep = render(Double(i) / fps)
        if let last = frames.last, memcmp(last.rep.bitmapData!, rep.bitmapData!, bytes) == 0 {
            frames[frames.count - 1].delay += 1 / fps
        } else {
            frames.append((rep, 1 / fps))
        }
    }
}
let url = URL(fileURLWithPath: "assets/demo.gif")
let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.gif.identifier as CFString, frames.count, nil)!
CGImageDestinationSetProperties(dest, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
for f in frames {
    CGImageDestinationAddImage(dest, f.rep.cgImage!, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFUnclampedDelayTime: f.delay, kCGImagePropertyGIFDelayTime: f.delay]] as CFDictionary)
}
guard CGImageDestinationFinalize(dest) else { fatalError("could not write GIF") }
print("frames:", frames.count, "seconds:", frames.reduce(0) { $0 + $1.delay })
if CommandLine.arguments.count > 1 {
    for t in [1.55, 3.0, 5.55, 6.8, 9.0, 12.0] {
        try! render(t).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "\(CommandLine.arguments[1])/f\(t).png"))
    }
}
