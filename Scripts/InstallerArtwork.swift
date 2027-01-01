import AppKit

// Finder draws the actual app and Applications icons over the middle row.
let output = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let canvas = NSRect(x: 0, y: 0, width: 620, height: 380)
let ink = NSColor(srgbRed: 0.09, green: 0.13, blue: 0.29, alpha: 1)
let indigo = NSColor(srgbRed: 0.27, green: 0.33, blue: 0.77, alpha: 1)

func center(_ text: String, y: CGFloat, size: CGFloat, weight: NSFont.Weight, color: NSColor) {
    let attributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: size, weight: weight), .foregroundColor: color
    ]
    let line = NSAttributedString(string: text, attributes: attributes)
    line.draw(at: NSPoint(x: round(canvas.midX - line.size().width / 2), y: round(y - line.size().height / 2)))
}

for scale in [1, 2] {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: 620 * scale, pixelsHigh: 380 * scale,
                                  bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                  colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    bitmap.size = canvas.size
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    NSGradient(starting: .white, ending: NSColor(srgbRed: 0.88, green: 0.91, blue: 1, alpha: 1))!
        .draw(in: canvas, angle: -65)
    center("Install MacMicMute", y: 330, size: 29, weight: .bold, color: ink)
    center("Drag MacMicMute into the Applications folder.", y: 297,
           size: 16, weight: .regular, color: ink)
    let arrow = NSBezierPath()
    arrow.move(to: .init(x: 276, y: 192))
    arrow.line(to: .init(x: 344, y: 192))
    arrow.move(to: .init(x: 328, y: 208))
    arrow.line(to: .init(x: 344, y: 192))
    arrow.line(to: .init(x: 328, y: 176))
    arrow.lineWidth = 5
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    indigo.setStroke()
    arrow.stroke()
    ink.setFill()
    NSRect(x: 0, y: 0, width: 620, height: 78).fill()
    center("Open MacMicMute from Applications.", y: 51, size: 15, weight: .semibold, color: .white)
    center("Click the mic in the menu bar or press ⌃⌘M to toggle mute.", y: 27,
           size: 14, weight: .regular, color: NSColor(white: 0.91, alpha: 1))
    NSGraphicsContext.restoreGraphicsState()
    let filename = scale == 1 ? "install.png" : "install@2x.png"
    try bitmap.representation(using: .png, properties: [:])!.write(to: output.appendingPathComponent(filename))
}
