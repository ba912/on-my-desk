import AppKit
import OnMyDeskCore

/// Draws the desk and the pile. Geometry follows docs/mockup/pile-mockup.html (y grows downward).
final class DeskView: NSView {
    var sheets: [Sheet] = [] { didSet { needsDisplay = true } }
    /// Stretches the desk sideways only; sheets keep their size.
    var deskWidthScale: Double = 1 { didSet { needsDisplay = true } }
    /// Scales everything.
    var overallScale: Double = 1 { didSet { needsDisplay = true } }
    var onClick: ((NSEvent) -> Void)?

    private static let baseWidth = 640.0
    // ponytail: fixed headroom above the desk (~80 sheets on one spot); taller piles are clipped.
    // Grow the canvas with the pile if that ever shows up.
    private static let baseHeight = 430.0
    private static let lanes: [(y: Double, scale: Double)] = [(318, 0.86), (331, 0.9), (344, 0.95), (357, 1)]
    private static let tilt = 0.36
    private static let lineWidth = 1.5

    static func size(deskWidthScale: Double, overallScale: Double) -> NSSize {
        NSSize(width: baseWidth * deskWidthScale * overallScale, height: baseHeight * overallScale)
    }

    override var isFlipped: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        // Left button only drags; the menu is on right-click (or control-click), so grabbing
        // the desk to move it never pops a menu.
        if event.modifierFlags.contains(.control) { onClick?(event) } else { grabPoint = event.locationInWindow }
    }

    // Moved by hand rather than with performDrag, so the move goes through setFrameOrigin and
    // DeskWindow's rule (no pushing down below the menu bar) applies.
    private var grabPoint = NSPoint.zero

    override func mouseDragged(with event: NSEvent) {
        let mouse = NSEvent.mouseLocation
        window?.setFrameOrigin(NSPoint(x: mouse.x - grabPoint.x, y: mouse.y - grabPoint.y))
    }

    override func rightMouseDown(with event: NSEvent) { onClick?(event) }

    override func draw(_ dirtyRect: NSRect) {
        guard let context = NSGraphicsContext.current?.cgContext else { return }
        context.scaleBy(x: overallScale, y: overallScale)
        context.setLineJoin(.round)
        context.setLineCap(.round)
        let width = Self.baseWidth * deskWidthScale

        drawDesk(context, width: width)

        // Heights are worked out on the widest (front) row; each row then maps x onto its own span.
        let placements = OnMyDeskCore.layout(sheets, deskWidth: width - 2 * Self.inset(lane: Self.lanes.count - 1))
        for lane in 0..<Self.lanes.count {
            let inset = Self.inset(lane: lane)
            for (sheet, place) in zip(sheets, placements) where place.lane == lane {
                drawSheet(context, sheet: sheet, place: place, x: inset + place.x * (width - 2 * inset))
            }
        }
    }

    /// How far in from the canvas edge a sheet's center must stay on this row so the sheet lies on the
    /// desk top: the top is a trapezoid, narrower at the back.
    private static func inset(lane: Int) -> Double {
        let (y, scale) = lanes[lane]
        let deskEdge = 30 + 44 * (372 - y) / 76   // left edge runs from (74, 296) down to (30, 372)
        return deskEdge + PileMetrics.sheetWidth / 2 * scale + 12
    }

    private func drawDesk(_ context: CGContext, width w: Double) {
        let legs = CGMutablePath()
        legs.addRect(CGRect(x: 58, y: 380, width: 7, height: 48))
        legs.addRect(CGRect(x: w - 65, y: 380, width: 7, height: 48))
        let front = CGPath(rect: CGRect(x: 30, y: 372, width: w - 60, height: 8), transform: nil)
        let top = CGMutablePath()
        top.addLines(between: [CGPoint(x: 74, y: 296), CGPoint(x: w - 74, y: 296),
                               CGPoint(x: w - 30, y: 372), CGPoint(x: 30, y: 372)])
        top.closeSubpath()

        for (path, alpha) in [(legs as CGPath, 0.15), (front, 0.35), (top as CGPath, 0.2)] {
            context.addPath(path)
            context.setFillColor(NSColor.white.withAlphaComponent(alpha).cgColor)
            context.fillPath()
            // a faint dark line under the light one keeps the desk readable on light wallpapers
            context.addPath(path)
            context.setStrokeColor(NSColor.black.withAlphaComponent(0.25).cgColor)
            context.setLineWidth(Self.lineWidth + 1.5)
            context.strokePath()
            context.addPath(path)
            context.setStrokeColor(NSColor.white.withAlphaComponent(0.85).cgColor)
            context.setLineWidth(Self.lineWidth)
            context.strokePath()
        }
    }

    private func drawSheet(_ context: CGContext, sheet: Sheet, place: Placement, x: Double) {
        let (laneY, scale) = Self.lanes[place.lane]
        let w = PileMetrics.sheetWidth, d = PileMetrics.sheetDepth, t = PileMetrics.sheetThickness
        let body = CGPath(roundedRect: CGRect(x: -w / 2, y: -d / 2, width: w, height: d),
                          cornerWidth: 6, cornerHeight: 6, transform: nil)
        let text = CGMutablePath()
        for (y, x2) in [(-24.0, 8.0), (-10.0, 18.0), (4.0, 18.0)] {
            text.move(to: CGPoint(x: -18, y: y))
            text.addLine(to: CGPoint(x: x2, y: y))
        }
        let color = (NSColor(hex: sheet.colorHex) ?? .systemBlue).cgColor
        let topY = laneY - place.height - t

        // Transform the path, not the context, so the line stays the same width after flattening.
        func lying(_ path: CGPath, dy: Double) -> CGPath {
            var transform = CGAffineTransform(rotationAngle: place.turn * .pi / 180)
                .concatenating(CGAffineTransform(scaleX: scale, y: Self.tilt * scale))
                .concatenating(CGAffineTransform(translationX: x, y: topY + dy))
            return path.copy(using: &transform) ?? path
        }
        func paint(_ path: CGPath, stroke: Bool) {
            context.addPath(path)
            context.setFillColor(NSColor.white.cgColor)
            context.fillPath()
            guard stroke else { return }
            context.addPath(path)
            context.setStrokeColor(color)
            context.setLineWidth(Self.lineWidth)
            context.strokePath()
        }

        paint(lying(body, dy: t), stroke: true)                                    // underside
        for dy in stride(from: t - 1, to: 0, by: -1) { paint(lying(body, dy: dy), stroke: false) }  // edge
        paint(lying(body, dy: 0), stroke: true)                                    // top face
        context.addPath(lying(text, dy: 0))
        context.setStrokeColor(color)
        context.setLineWidth(Self.lineWidth)
        context.strokePath()
    }
}

extension NSColor {
    /// "#rrggbb"
    convenience init?(hex: String) {
        let digits = hex.hasPrefix("#") ? String(hex.dropFirst()) : hex
        guard digits.count == 6, let value = UInt32(digits, radix: 16) else { return nil }
        self.init(srgbRed: CGFloat((value >> 16) & 0xFF) / 255, green: CGFloat((value >> 8) & 0xFF) / 255,
                  blue: CGFloat(value & 0xFF) / 255, alpha: 1)
    }

    var hex: String {
        guard let c = usingColorSpace(.sRGB) else { return "#3b82f6" }
        return String(format: "#%02x%02x%02x", Int(round(c.redComponent * 255)),
                      Int(round(c.greenComponent * 255)), Int(round(c.blueComponent * 255)))
    }
}
