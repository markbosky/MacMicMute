import AppKit

@MainActor
func statusSymbol(_ name: String) -> NSImage? {
    NSImage(systemSymbolName: name, accessibilityDescription: nil)?
        .withSymbolConfiguration(.init(pointSize: 15, weight: .medium))
}

// Preserve native template rendering while reserving space for the status badge.
@MainActor
func paddedSymbol(_ name: String) -> NSImage? {
    guard let symbol = statusSymbol(name) else { return nil }
    let image = NSImage(size: NSSize(width: 28, height: 18), flipped: false) { bounds in
        let scale = min(18 / symbol.size.width, bounds.height / symbol.size.height, 1)
        let width = symbol.size.width * scale
        let height = symbol.size.height * scale
        symbol.draw(in: NSRect(x: (18 - width) / 2, y: (18 - height) / 2, width: width, height: height))
        return true
    }
    image.isTemplate = true
    return image
}

final class StatusBadge: NSView {
    var usesDots = false
    var increaseContrast = false {
        didSet { needsDisplay = true }
    }
    var shape: Presentation.Badge? {
        didSet {
            isHidden = shape == nil
            needsDisplay = true
        }
    }

    func install(in button: NSButton) {
        setAccessibilityElement(false)
        translatesAutoresizingMaskIntoConstraints = false
        button.addSubview(self)
        NSLayoutConstraint.activate([
            widthAnchor.constraint(equalToConstant: 10),
            heightAnchor.constraint(equalToConstant: 10),
            centerYAnchor.constraint(equalTo: button.centerYAnchor),
            centerXAnchor.constraint(equalTo: button.centerXAnchor, constant: 9)
        ])
    }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func draw(_ dirtyRect: NSRect) {
        guard let shape else { return }
        // Outline both shapes with the menu foreground so their edges survive grayscale.
        NSColor.labelColor.setStroke()
        if usesDots || shape == .circle {
            let circle = NSBezierPath(ovalIn: bounds.insetBy(dx: 1.5, dy: 1.5))
            (shape == .circle ? NSColor.systemGreen : NSColor.systemRed).setFill()
            circle.fill()
            circle.lineWidth = increaseContrast ? 2 : 1
            circle.stroke()
        } else {
            let cross = NSBezierPath()
            cross.lineCapStyle = .round
            cross.move(to: .init(x: 2, y: 2))
            cross.line(to: .init(x: 8, y: 8))
            cross.move(to: .init(x: 2, y: 8))
            cross.line(to: .init(x: 8, y: 2))
            cross.lineWidth = 4
            cross.stroke()
            NSColor.systemRed.setStroke()
            cross.lineWidth = increaseContrast ? 1.5 : 2.25
            cross.stroke()
        }
    }
}
