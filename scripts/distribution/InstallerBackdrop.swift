// SPDX-License-Identifier: GPL-2.0-or-later
// Render the Finder window artwork at both display scales. Finder draws the icons and their names.
import AppKit

func backdrop(scale: Int, directory: URL) throws {
    let size = NSSize(width: 660, height: 390)
    guard let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 660 * scale, pixelsHigh: 390 * scale,
                                        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
          let context = NSGraphicsContext(bitmapImageRep: bitmap) else { throw CocoaError(.coderInvalidValue) }
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = context
    context.cgContext.scaleBy(x: CGFloat(scale), y: CGFloat(scale))
    let bounds = NSRect(origin: .zero, size: size)
    let gold = NSColor(srgbRed: 1, green: 0.72, blue: 0.32, alpha: 1)
    let slate = NSColor(srgbRed: 0.07, green: 0.12, blue: 0.16, alpha: 1)
    NSGradient(starting: .black, ending: slate)?.draw(in: bounds, angle: 74)
    for i in 0..<230 {
        let x = CGFloat((i * 331 + i * i * 13) % 659)
        let y = CGFloat((i * 17 + i * i * 5) % 389)
        let d: CGFloat = i.isMultiple(of: 9) ? 1.6 : 0.85
        NSColor.white.withAlphaComponent(0.16 + CGFloat(i % 6) * 0.06).setFill()
        NSBezierPath(ovalIn: NSRect(x: x, y: y, width: d, height: d)).fill()
    }
    func centered(_ text: String, y: CGFloat, font: NSFont, color: NSColor, spacing: CGFloat = 0) {
        let label = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color, .kern: spacing])
        label.draw(at: NSPoint(x: (size.width - label.size().width) / 2, y: y))
    }
    centered("PARSEC MERCHANT", y: 306, font: .systemFont(ofSize: 29, weight: .black), color: .white, spacing: 2.5)
    centered("Drag Parsec Merchant to Applications", y: 275, font: .systemFont(ofSize: 17, weight: .medium), color: gold)
    for x in [163, 497] {
        let ring = NSBezierPath(ovalIn: NSRect(x: x - 75, y: 116, width: 150, height: 150))
        gold.withAlphaComponent(0.22).setStroke()
        ring.stroke()
    }
    let route = NSBezierPath()
    route.move(to: NSPoint(x: 272, y: 191))
    route.line(to: NSPoint(x: 388, y: 191))
    route.move(to: NSPoint(x: 373, y: 205))
    route.line(to: NSPoint(x: 388, y: 191))
    route.line(to: NSPoint(x: 373, y: 177))
    route.lineWidth = 3
    route.lineCapStyle = .round
    route.lineJoinStyle = .round
    gold.setStroke()
    route.stroke()
    centered("Eject this disk, then open the game from Applications.", y: 32, font: .systemFont(ofSize: 14), color: .white)
    context.flushGraphics()
    guard let data = bitmap.representation(using: .png, properties: [:]) else { throw CocoaError(.fileWriteUnknown) }
    let name = scale == 1 ? "Install.png" : "Install@2x.png"
    try data.write(to: directory.appendingPathComponent(name))
}

for scale in 1...2 {
    try backdrop(scale: scale, directory: URL(fileURLWithPath: CommandLine.arguments[1]))
}
