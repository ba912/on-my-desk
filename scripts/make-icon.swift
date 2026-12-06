// Draws the app icon and writes a 1024px PNG. Usage: swift scripts/make-icon.swift out.png
import AppKit

let size = 1024.0
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size), pixelsHigh: Int(size), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let context = NSGraphicsContext.current!.cgContext
context.translateBy(x: 0, y: size)
context.scaleBy(x: 1, y: -1)   // y grows downward, like the desk drawing

// background tile (Apple's icon grid: 824pt tile centered in 1024)
let tile = CGPath(roundedRect: CGRect(x: 100, y: 100, width: 824, height: 824), cornerWidth: 185, cornerHeight: 185, transform: nil)
context.addPath(tile)
context.clip()
let colors = [CGColor(red: 0.17, green: 0.23, blue: 0.40, alpha: 1), CGColor(red: 0.29, green: 0.42, blue: 0.54, alpha: 1)]
let gradient = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: colors as CFArray, locations: [0, 1])!
context.drawLinearGradient(gradient, start: CGPoint(x: 100, y: 100), end: CGPoint(x: 924, y: 924), options: [])

// three sheets lying on top of each other, bottom first
let sheets: [(y: Double, turn: Double, color: CGColor)] = [
    (640, -14, CGColor(red: 0.06, green: 0.73, blue: 0.51, alpha: 1)),
    (545, 10, CGColor(red: 0.96, green: 0.62, blue: 0.04, alpha: 1)),
    (450, -5, CGColor(red: 0.23, green: 0.51, blue: 0.96, alpha: 1)),
]
context.setLineJoin(.round)
context.setLineCap(.round)
for (index, sheet) in sheets.enumerated() {
    var transform = CGAffineTransform(rotationAngle: sheet.turn * .pi / 180)
        .concatenating(CGAffineTransform(scaleX: 1, y: 0.52))
        .concatenating(CGAffineTransform(translationX: 512, y: sheet.y))
    let body = CGPath(roundedRect: CGRect(x: -210, y: -280, width: 420, height: 560), cornerWidth: 40, cornerHeight: 40, transform: &transform)
    context.addPath(body)
    context.setFillColor(.white)
    context.fillPath()
    context.addPath(body)
    context.setStrokeColor(sheet.color)
    context.setLineWidth(22)
    context.strokePath()
    guard index == sheets.count - 1 else { continue }
    let text = CGMutablePath()
    for (y, x2) in [(-150.0, 40.0), (-50.0, 120.0), (50.0, 120.0)] {
        text.move(to: CGPoint(x: -120, y: y), transform: transform)
        text.addLine(to: CGPoint(x: x2, y: y), transform: transform)
    }
    context.addPath(text)
    context.strokePath()
}
NSGraphicsContext.current = nil
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
