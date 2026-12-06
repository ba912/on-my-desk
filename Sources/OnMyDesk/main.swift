import AppKit
import OnMyDeskCore

func makeDeskWindow(size: NSSize) -> NSWindow {
    let window = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                          styleMask: .borderless, backing: .buffered, defer: false)
    window.isOpaque = false
    window.backgroundColor = .clear
    window.hasShadow = false
    window.isReleasedWhenClosed = false
    window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
    return window
}

func applyLevel(_ window: NSWindow, alwaysOnTop: Bool) {
    // off: one step below normal windows, so the desk sits on the desktop under everything else
    window.level = alwaysOnTop ? .floating
        : NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.normalWindow)) - 1)
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var window: NSWindow!

    func applicationDidFinishLaunching(_ notification: Notification) {
        window = makeDeskWindow(size: NSSize(width: 640, height: 430))
        let view = DeskView()
        view.onClick = { _ in print("click") }
        window.contentView = view
        applyLevel(window, alwaysOnTop: CommandLine.arguments.contains("--top"))
        if let screen = NSScreen.main {
            let f = screen.visibleFrame
            window.setFrameOrigin(NSPoint(x: f.midX - 320, y: f.minY + 40))
        }
        window.orderFrontRegardless()
    }
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
