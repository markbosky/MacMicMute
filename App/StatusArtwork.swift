import AppKit

@MainActor
func statusSymbol(_ name: String) -> NSImage? {
    NSImage(systemSymbolName: name, accessibilityDescription: nil)?
        .withSymbolConfiguration(.init(pointSize: 15, weight: .medium))
}

// Preserve native template rendering while reserving space for the colored dot.
@MainActor
func paddedSymbol(_ name: String) -> NSImage? {
    guard let symbol = statusSymbol(name) else { return nil }
    let image = NSImage(size: NSSize(width: 26, height: 18), flipped: false) { bounds in
        let scale = min(18 / symbol.size.width, bounds.height / symbol.size.height, 1)
        let width = symbol.size.width * scale
        let height = symbol.size.height * scale
        symbol.draw(in: NSRect(x: (18 - width) / 2, y: (18 - height) / 2, width: width, height: height))
        return true
    }
    image.isTemplate = true
    return image
}

final class StatusDot: NSView {
    var accent: Presentation.Accent = .gray {
        didSet { needsDisplay = true }
    }

    func install(in button: NSButton) {
        setAccessibilityElement(false)
        translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(self)
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 8),
            heightAnchor.constraint(equalToConstant: 8),
            centerYAnchor.constraint(equalTo: button.centerYAnchor),
            centerXAnchor.constraint(equalTo: button.centerXAnchor, constant: 10)
        ])
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        let color: NSColor = switch accent {
        case .red: .systemRed
        case .green: .systemGreen
        case .amber: .systemOrange
        case .gray: .systemGray
        }
        let circle = NSBezierPath(ovalIn: bounds.insetBy(dx: 0.75, dy: 0.75))
        color.setFill()
        circle.fill()
        NSColor.labelColor.withAlphaComponent(0.45).setStroke()
        circle.lineWidth = 0.75
        circle.stroke()
    }
}
