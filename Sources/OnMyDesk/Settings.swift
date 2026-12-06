import AppKit
import OnMyDeskCore
import Security
import ServiceManagement
import SwiftUI

/// Everything the user can change, kept in UserDefaults. The GitHub token is NOT here; see `Keychain`.
final class Settings: ObservableObject {
    private let defaults: UserDefaults

    @Published var filters: [Filter] { didSet { defaults.set(try? JSONEncoder().encode(filters), forKey: "filters") } }
    @Published var overallScale: Double { didSet { defaults.set(overallScale, forKey: "overallScale") } }
    @Published var deskWidthScale: Double { didSet { defaults.set(deskWidthScale, forKey: "deskWidthScale") } }
    @Published var opacity: Double { didSet { defaults.set(opacity, forKey: "opacity") } }
    @Published var alwaysOnTop: Bool { didSet { defaults.set(alwaysOnTop, forKey: "alwaysOnTop") } }
    @Published var showMenuBarIcon: Bool { didSet { defaults.set(showMenuBarIcon, forKey: "showMenuBarIcon") } }
    @Published var showDockIcon: Bool { didSet { defaults.set(showDockIcon, forKey: "showDockIcon") } }
    var deskOrigin: CGPoint? {
        didSet { defaults.set(deskOrigin.map { [$0.x, $0.y] }, forKey: "deskOrigin") }
    }

    static let scaleRange = 0.5...2.0
    static let widthRange = 0.6...1.6
    static let opacityRange = 0.2...1.0   // never fully invisible, so the desk can always be found

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        func number(_ key: String, _ fallback: Double, _ range: ClosedRange<Double>) -> Double {
            guard let value = defaults.object(forKey: key) as? Double else { return fallback }
            return min(range.upperBound, max(range.lowerBound, value))
        }
        filters = defaults.data(forKey: "filters").flatMap { try? JSONDecoder().decode([Filter].self, from: $0) } ?? []
        overallScale = number("overallScale", 1, Self.scaleRange)
        deskWidthScale = number("deskWidthScale", 1, Self.widthRange)
        opacity = number("opacity", 1, Self.opacityRange)
        alwaysOnTop = defaults.bool(forKey: "alwaysOnTop")
        showMenuBarIcon = defaults.object(forKey: "showMenuBarIcon") as? Bool ?? true
        showDockIcon = defaults.bool(forKey: "showDockIcon")
        if let xy = defaults.array(forKey: "deskOrigin") as? [Double], xy.count == 2 {
            deskOrigin = CGPoint(x: xy[0], y: xy[1])
        }
    }

    func nextColor() -> String {
        Filter.palette.first { color in !filters.contains { $0.colorHex == color } }
            ?? Filter.palette[filters.count % Filter.palette.count]
    }
}

enum Keychain {
    private static let base: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "app.onmydesk.OnMyDesk",
        kSecAttrAccount as String: "github-token",
    ]

    static func token() -> String? {
        var query = base
        query[kSecReturnData as String] = true
        var item: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &item) == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// Pass nil or an empty string to remove the token. Returns false if the Keychain refused.
    @discardableResult
    static func setToken(_ token: String?) -> Bool {
        SecItemDelete(base as CFDictionary)
        guard let token, !token.isEmpty else { return true }
        var item = base
        item[kSecValueData as String] = Data(token.utf8)
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }
}

struct SettingsView: View {
    @ObservedObject var settings: Settings
    var tokenChanged: () -> Void

    var body: some View {
        TabView {
            FiltersTab(settings: settings).tabItem { Text("Filters") }
            GeneralTab(settings: settings, tokenChanged: tokenChanged).tabItem { Text("General") }
        }
        .padding()
        .frame(width: 620, height: 420)
    }
}

private struct FiltersTab: View {
    @ObservedObject var settings: Settings

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Each filter is a GitHub search. Every matching pull request becomes one sheet on the desk, in the filter's color. A pull request matched by several filters takes the color of the one highest in the list.")
                .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)

            List {
                ForEach($settings.filters) { $filter in
                    HStack {
                        ColorPicker("", selection: Binding(
                            get: { Color(nsColor: NSColor(hex: filter.colorHex) ?? .systemBlue) },
                            set: { filter.colorHex = NSColor($0).hex }), supportsOpacity: false)
                            .labelsHidden()
                        TextField("Name", text: $filter.name).frame(width: 150)
                        TextField("GitHub search query", text: $filter.query).font(.body.monospaced())
                        Button { settings.filters.removeAll { $0.id == filter.id } } label: { Image(systemName: "trash") }
                            .buttonStyle(.borderless).help("Remove this filter")
                    }
                }
                .onMove { settings.filters.move(fromOffsets: $0, toOffset: $1) }
            }
            .overlay { if settings.filters.isEmpty { Text("No filters yet. Add one below.").foregroundStyle(.secondary) } }

            HStack {
                Menu("Add filter") {
                    Button("Open PRs in a repo…") { add("owner/repo", Filter.repoPreset("OWNER/REPO")) }
                    Button("Review requested from me") { add("Review requests", Filter.reviewRequestedQuery) }
                    Button("My open PRs") { add("My PRs", Filter.myPRsQuery) }
                    Button("Custom query…") { add("Custom", "is:pr is:open ") }
                }
                .frame(width: 130)
                Spacer()
                Link("GitHub search syntax", destination: URL(string: "https://docs.github.com/search-github/searching-on-github/searching-issues-and-pull-requests")!)
            }
        }
        .padding()
    }

    private func add(_ name: String, _ query: String) {
        settings.filters.append(Filter(name: name, query: query, colorHex: settings.nextColor()))
    }
}

private struct GeneralTab: View {
    @ObservedObject var settings: Settings
    var tokenChanged: () -> Void
    @State private var token = ""
    // Filled in onAppear: reading the Keychain in an initializer would run on every re-render.
    @State private var tokenStatus = ""
    @State private var launchAtLogin = false

    var body: some View {
        Form {
            Section("GitHub") {
                HStack {
                    SecureField("Personal access token", text: $token)
                    Button("Save") {
                        // a token pasted with a stray space or newline would look "invalid or expired"
                        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
                        let saved = Keychain.setToken(trimmed)
                        tokenStatus = !saved ? "Could not save the token to your Keychain."
                            : trimmed.isEmpty ? "Token removed." : "Token saved in your Keychain."
                        token = ""
                        tokenChanged()
                    }
                }
                Text(tokenStatus + " Read-only access to pull requests is enough. Save an empty field to remove it.")
                    .font(.callout).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Section("Desk") {
                Slider(value: $settings.overallScale, in: Settings.scaleRange) { Text("Size") }
                Slider(value: $settings.deskWidthScale, in: Settings.widthRange) { Text("Desk width") }
                Slider(value: $settings.opacity, in: Settings.opacityRange) { Text("Opacity") }
                Toggle("Always on top", isOn: $settings.alwaysOnTop)
            }
            Section("App") {
                Toggle("Show menu bar icon", isOn: $settings.showMenuBarIcon)
                Toggle("Show Dock icon", isOn: $settings.showDockIcon)
                Toggle("Launch at login", isOn: Binding(get: { launchAtLogin }, set: { on in
                    try? on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
                    launchAtLogin = SMAppService.mainApp.status == .enabled
                }))
                Text("If both icons are hidden, open On My Desk again from Applications to get back here.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .onAppear {
            tokenStatus = Keychain.token() == nil ? "No token saved. Public repositories still work."
                : "A token is saved in your Keychain."
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}
