import AppKit
import Combine
import OnMyDeskCore
import SwiftUI

/// AppKit pushes a window down until its top is below the menu bar. The top of the desk window
/// is empty headroom for tall piles, so that rule kept the desk itself far from the top.
final class DeskWindow: NSWindow {
    override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect { frameRect }
}

func makeDeskWindow(size: NSSize) -> NSWindow {
    let window = DeskWindow(contentRect: NSRect(origin: .zero, size: size),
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

func argument(after flag: String) -> String? {
    let args = CommandLine.arguments
    guard let i = args.firstIndex(of: flag), i + 1 < args.count else { return nil }
    return args[i + 1]
}

func demoSheets(_ count: Int) -> [Sheet] {
    (0..<max(0, count)).map { i in
        Sheet(prID: 1000 + i, colorHex: Filter.palette[(i * 7 + i / 3) % 3], createdAt: Date(timeIntervalSince1970: Double(i)))
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let settings = Settings()
    let deskView = DeskView()
    let menu = NSMenu()
    var window: NSWindow!
    var statusItem: NSStatusItem!
    var settingsWindow: NSWindow?
    var subscriptions = Set<AnyCancellable>()

    var token = Keychain.token()
    let status = RefreshStatus()
    var refreshGeneration = 0
    let demoCount = argument(after: "--demo").flatMap { Int($0) }

    func applicationDidFinishLaunching(_ notification: Notification) {
        installMainMenu()
        menu.delegate = self
        deskView.onClick = { [unowned self] event in NSMenu.popUpContextMenu(menu, with: event, for: deskView) }

        window = makeDeskWindow(size: DeskView.size(deskWidthScale: 1, overallScale: 1))
        window.contentView = deskView

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.image = NSImage(systemSymbolName: "square.stack.3d.up", accessibilityDescription: "On My Desk")
        statusItem.button?.imagePosition = .imageLeading
        statusItem.menu = menu

        applyAppearance()
        placeWindow()
        window.orderFrontRegardless()
        // Remember where the desk is dragged to; bring it back if its display goes away.
        NotificationCenter.default.addObserver(forName: NSWindow.didMoveNotification, object: window, queue: .main) {
            [unowned self] _ in settings.deskOrigin = window.frame.origin
        }
        // after sleep the last result (or "Can't reach GitHub") is stale
        NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification, object: nil,
                                                          queue: .main) { [unowned self] _ in refresh() }
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                               object: nil, queue: .main) { [unowned self] _ in placeWindow() }

        // Sliders and toggles apply at once; `objectWillChange` fires before the value is stored.
        // DispatchQueue.main (not RunLoop.main) so it also runs while a slider is being dragged.
        settings.objectWillChange.receive(on: DispatchQueue.main)
            .sink { [unowned self] in applyAppearance() }.store(in: &subscriptions)
        // Typing in a query should not fire a request per keystroke.
        settings.$filters.dropFirst().removeDuplicates().debounce(for: .seconds(1), scheduler: DispatchQueue.main)
            .sink { [unowned self] _ in refresh() }.store(in: &subscriptions)

        if let demoCount {
            deskView.sheets = demoSheets(demoCount)
            updateCounts()
        } else {
            refresh()
            Timer.scheduledTimer(withTimeInterval: 300, repeats: true) { [unowned self] _ in refresh() }
            if settings.filters.isEmpty { openSettings() }
        }
    }

    /// Launching the app again while it runs always opens Settings, even with every icon hidden.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        openSettings()
        return true
    }

    // MARK: Appearance

    func applyAppearance() {
        deskView.deskWidthScale = settings.deskWidthScale
        deskView.overallScale = settings.overallScale
        let size = DeskView.size(deskWidthScale: settings.deskWidthScale, overallScale: settings.overallScale)
        if window.frame.size != size { window.setFrame(NSRect(origin: window.frame.origin, size: size), display: true) }
        window.alphaValue = settings.opacity
        applyLevel(window, alwaysOnTop: settings.alwaysOnTop)
        statusItem.isVisible = settings.showMenuBarIcon
        let policy: NSApplication.ActivationPolicy = settings.showDockIcon ? .regular : .accessory
        if NSApp.activationPolicy() != policy { NSApp.setActivationPolicy(policy) }
        updateCounts()
        // growing the desk from its corner can push it off the screen
        if !deskIsReachable(window.frame, on: NSScreen.screens.map(\.visibleFrame)) { placeWindow() }
    }

    func placeWindow() {
        let size = window.frame.size
        let screens = NSScreen.screens.map(\.visibleFrame)
        if let origin = settings.deskOrigin, deskIsReachable(NSRect(origin: origin, size: size), on: screens) {
            window.setFrameOrigin(origin)
        } else if let screen = NSScreen.main ?? NSScreen.screens.first {
            // first run, or the saved spot is no longer on any display
            window.setFrameOrigin(NSPoint(x: screen.visibleFrame.midX - size.width / 2, y: screen.visibleFrame.minY + 20))
        }
    }

    func updateCounts() {
        let count = deskView.sheets.count
        NSApp.dockTile.badgeLabel = count > 0 ? "\(count)" : nil
        // "!" means the last refresh failed; the menu and Settings say why
        statusItem.button?.title = (count > 0 ? "\(count)" : "") + (status.error == nil ? "" : " !")
        deskView.toolTip = status.error
    }

    // MARK: Refresh

    func refresh() {
        guard demoCount == nil else { return }
        refreshGeneration += 1
        let generation = refreshGeneration
        let filters = settings.filters.filter(\.isRunnable)
        let token = token
        Task { @MainActor in
            var results: [(filter: Filter, prs: [PullRequest])] = []
            var totals: [UUID: Int] = [:]
            var failure: String?
            for filter in filters {
                do {
                    let result = try await GitHub.search(query: filter.query, token: token)
                    results.append((filter, result.prs))
                    totals[filter.id] = result.total
                } catch {
                    failure = "\(filter.name): \(error.localizedDescription)"
                    break
                }
            }
            guard generation == self.refreshGeneration else { return }   // a newer refresh superseded this one
            self.status.error = failure
            if failure == nil {   // on any failure keep the last pile rather than showing a partial one
                self.status.totals = totals
                self.status.updated = Date()
                self.deskView.sheets = mergeSheets(results)
            }
            self.updateCounts()
        }
    }

    // MARK: Menu (shared by the desk and the menu bar icon)

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        for filter in settings.filters {
            let title = NSMutableAttributedString(string: "● ", attributes: [
                .foregroundColor: NSColor(hex: filter.colorHex) ?? .systemBlue, .font: NSFont.menuFont(ofSize: 0)])
            let count = demoCount != nil ? "" : status.totals[filter.id].map { "    \($0)" } ?? "    –"
            title.append(NSAttributedString(string: filter.name + count, attributes: [.font: NSFont.menuFont(ofSize: 0)]))
            let item = NSMenuItem(title: filter.name, action: #selector(openFilter(_:)), keyEquivalent: "")
            item.attributedTitle = title
            item.representedObject = filter.query
            item.toolTip = filter.query
            item.target = self
            menu.addItem(item)
        }
        if settings.filters.isEmpty { menu.addItem(disabled("No filters yet")) }
        if let error = status.error {
            // GitHub's reasons can run past 100 characters and would stretch the menu
            let item = disabled(error.count > 80 ? error.prefix(79) + "…" : error)
            item.toolTip = error
            menu.addItem(item)
        }
        menu.addItem(.separator())
        for (title, action, key) in [("Refresh", #selector(refreshNow), "r"), ("Settings…", #selector(openSettings), ","),
                                     ("Quit On My Desk", #selector(quit), "q")] {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
            item.target = self
            menu.addItem(item)
        }
    }

    private func disabled(_ title: String) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        return item
    }

    @objc func openFilter(_ sender: NSMenuItem) {
        guard let query = sender.representedObject as? String else { return }
        NSWorkspace.shared.open(GitHub.webURL(query: query))
    }

    @objc func refreshNow() { refresh() }
    @objc func quit() { NSApp.terminate(nil) }

    @objc func openSettings() {
        if settingsWindow == nil {
            let view = SettingsView(settings: settings, status: status) { [unowned self] in
                token = Keychain.token()
                refresh()
            }
            let window = NSWindow(contentViewController: NSHostingController(rootView: view))
            window.title = "On My Desk Settings"
            window.styleMask = [.titled, .closable, .miniaturizable]
            window.isReleasedWhenClosed = false
            window.center()
            settingsWindow = window
        }
        NSApp.activate(ignoringOtherApps: true)
        settingsWindow?.makeKeyAndOrderFront(nil)
    }

    /// Without a main menu, ⌘V and friends do nothing in the Settings text fields.
    private func installMainMenu() {
        let main = NSMenu()
        let appItem = NSMenuItem()
        appItem.submenu = NSMenu()
        appItem.submenu?.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",").target = self
        appItem.submenu?.addItem(withTitle: "Quit On My Desk", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        main.addItem(appItem)
        let editItem = NSMenuItem()
        let edit = NSMenu(title: "Edit")
        edit.addItem(withTitle: "Undo", action: Selector(("undo:")), keyEquivalent: "z")
        edit.addItem(withTitle: "Cut", action: #selector(NSText.cut(_:)), keyEquivalent: "x")
        edit.addItem(withTitle: "Copy", action: #selector(NSText.copy(_:)), keyEquivalent: "c")
        edit.addItem(withTitle: "Paste", action: #selector(NSText.paste(_:)), keyEquivalent: "v")
        edit.addItem(withTitle: "Select All", action: #selector(NSText.selectAll(_:)), keyEquivalent: "a")
        editItem.submenu = edit
        main.addItem(editItem)
        NSApp.mainMenu = main
    }
}

// MARK: Command-line helpers (used for checks and screenshots, not by the app itself)

/// `--probe "<query>" [--snapshot <file.png>]`: run one search and print the counts; with `--snapshot`, also
/// draw the result. Uses the token in $GITHUB_TOKEN if set (never the Keychain).
if let query = argument(after: "--probe") {
    Task { @MainActor in
        do {
            let result = try await GitHub.search(query: query, token: ProcessInfo.processInfo.environment["GITHUB_TOKEN"])
            print("total=\(result.total) fetched=\(result.prs.count)")
            if let path = argument(after: "--snapshot") {
                let filter = Filter(name: "probe", query: query, colorHex: Filter.palette[0])
                writeSnapshot(mergeSheets([(filter, result.prs)]), to: path)
            }
        } catch { print("error: \(error.localizedDescription)") }
        exit(0)
    }
    RunLoop.main.run()
}

/// `--demo <n> --snapshot <file.png> [--width <scale>] [--bg <#hex>]`: draw fake sheets to a PNG and exit.
if let path = argument(after: "--snapshot") {
    writeSnapshot(demoSheets(argument(after: "--demo").flatMap { Int($0) } ?? 0), to: path)
    exit(0)
}

func writeSnapshot(_ sheets: [Sheet], to path: String) {
    let widthScale = argument(after: "--width").flatMap { Double($0) } ?? 1
    let view = DeskView(frame: NSRect(origin: .zero, size: DeskView.size(deskWidthScale: widthScale, overallScale: 1)))
    view.deskWidthScale = widthScale
    view.sheets = sheets
    let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds)!
    if let background = argument(after: "--bg").flatMap({ NSColor(hex: $0) }) {
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        background.setFill()
        NSRect(origin: .zero, size: rep.size).fill()
        NSGraphicsContext.current = nil
    }
    view.cacheDisplay(in: view.bounds, to: rep)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path))
}

let app = NSApplication.shared
let delegate = AppDelegate()
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
