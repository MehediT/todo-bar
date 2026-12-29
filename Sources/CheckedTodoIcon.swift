import AppKit

/// A completed to-do in a rounded square, shared by the menu bar and the app icon.
enum CheckedTodoIcon {
    private static let menuBarSize: CGFloat = 18
    private static let menuBarInset: CGFloat = 1
    private static let red = NSColor(srgbRed: 0.89, green: 0.26, blue: 0.20, alpha: 1)
    private static let darkRed = NSColor(srgbRed: 0.76, green: 0.16, blue: 0.13, alpha: 1)

    /// Template image: macOS picks its color to match the menu bar.
    static func menuBarImage() -> NSImage {
        let image = NSImage(size: NSSize(width: menuBarSize, height: menuBarSize), flipped: false) { bounds in
            let square = bounds.insetBy(dx: menuBarInset, dy: menuBarInset)
            NSColor.black.set()
            tile(in: square).fill()
            NSGraphicsContext.current?.compositingOperation = .destinationOut
            circle(in: square).fill()
            NSGraphicsContext.current?.compositingOperation = .sourceOver
            check(in: square).stroke()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "To-dos"
        return image
    }

    static func drawAppIcon(in bounds: NSRect) {
        // Margin of the macOS icon grid.
        let margin = bounds.width * 100 / 1024
        let square = bounds.insetBy(dx: margin, dy: margin)
        NSGradient(starting: red, ending: darkRed)?.draw(in: tile(in: square), angle: -90)
        NSColor.white.setFill()
        circle(in: square).fill()
        darkRed.setStroke()
        check(in: square).stroke()
    }

    private static func tile(in square: NSRect) -> NSBezierPath {
        let radius = square.width * 0.225
        return NSBezierPath(roundedRect: square, xRadius: radius, yRadius: radius)
    }

    private static func circle(in square: NSRect) -> NSBezierPath {
        let inset = square.width * 0.16
        return NSBezierPath(ovalIn: square.insetBy(dx: inset, dy: inset))
    }

    private static func check(in square: NSRect) -> NSBezierPath {
        func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint {
            NSPoint(x: square.minX + x * square.width, y: square.minY + y * square.height)
        }

        let path = NSBezierPath()
        path.lineWidth = square.width * 0.095
        path.lineCapStyle = .round
        path.lineJoinStyle = .round
        path.move(to: point(0.34, 0.50))
        path.line(to: point(0.455, 0.385))
        path.line(to: point(0.67, 0.61))
        return path
    }
}
