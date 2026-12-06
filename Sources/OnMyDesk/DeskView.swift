import AppKit

final class DeskView: NSView {
    var onClick: ((NSEvent) -> Void)?

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        // spike: one translucent box, the rest of the window stays fully transparent
        NSColor.white.withAlphaComponent(0.4).setFill()
        NSBezierPath(roundedRect: bounds.insetBy(dx: 120, dy: 120), xRadius: 12, yRadius: 12).fill()
    }

    override func mouseDown(with event: NSEvent) {
        guard let window else { return }
        let before = window.frame.origin
        window.performDrag(with: event)   // returns when the mouse is released
        let after = window.frame.origin
        if hypot(after.x - before.x, after.y - before.y) < 3 { onClick?(event) }
    }
}
