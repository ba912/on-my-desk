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

/// What the last refresh found, shown in the menu and in Settings so the user can see it working.
final class RefreshStatus: ObservableObject {
    @Published var totals: [UUID: Int] = [:]   // matches on GitHub per filter (can exceed the sheets drawn)
    @Published var error: String?
    @Published var updated: Date?
}

enum Keychain {
    private static let base: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "app.onmydesk.OnMyDesk",
        kSecAttrAccount as String: "github-token",
    ]

    /// True when a token exists but macOS would not hand it over (the user pressed Deny, or the app was rebuilt
    /// and is no longer the one that saved it). Different from "nothing saved".
    private(set) static var readWasBlocked = false

    static func token() -> String? {
        var query = base
        query[kSecReturnData as String] = true
        var item: CFTypeRef?
        let result = SecItemCopyMatching(query as CFDictionary, &item)
        readWasBlocked = result != errSecSuccess && result != errSecItemNotFound
        guard result == errSecSuccess, let data = item as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// Pass nil or an empty string to remove the token. Returns false if the Keychain refused.
    @discardableResult
    static func setToken(_ token: String?) -> Bool {
        guard let token, !token.isEmpty else {
            SecItemDelete(base as CFDictionary)
            return true
        }
        let data = Data(token.utf8)
        // Update in place first, so a failed save does not throw away the token that was there.
        if SecItemUpdate(base as CFDictionary, [kSecValueData as String: data] as CFDictionary) == errSecSuccess { return true }
        SecItemDelete(base as CFDictionary)   // missing, or owned by an older build of the app
        var item = base
        item[kSecValueData as String] = data
        return SecItemAdd(item as CFDictionary, nil) == errSecSuccess
    }
}

struct SettingsView: View {
    @ObservedObject var settings: Settings
    @ObservedObject var status: RefreshStatus
    var tokenChanged: () -> Void

    var body: some View {
        TabView {
            FiltersTab(settings: settings, status: status).tabItem { Text("Filters") }
            GeneralTab(settings: settings, tokenChanged: tokenChanged).tabItem { Text("General") }
        }
        .padding()
        .frame(width: 620, height: 420)
    }
}

private struct FiltersTab: View {
    @ObservedObject var settings: Settings
    @ObservedObject var status: RefreshStatus
    @State private var askingForRepo = false
    @State private var repo = ""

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
                        // how many pull requests GitHub found for this filter at the last refresh
                        Text(status.totals[filter.id].map(String.init) ?? "–")
                            .monospacedDigit().foregroundStyle(.secondary).frame(width: 34, alignment: .trailing)
                            .help("Pull requests found at the last refresh")
                        Button { settings.filters.removeAll { $0.id == filter.id } } label: { Image(systemName: "trash") }
                            .buttonStyle(.borderless).help("Remove this filter")
                    }
                }
                .onMove { settings.filters.move(fromOffsets: $0, toOffset: $1) }
            }
            .overlay { if settings.filters.isEmpty { Text("No filters yet. Add one below.").foregroundStyle(.secondary) } }

            if let error = status.error {
                Label(error, systemImage: "exclamationmark.triangle.fill").foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            } else if let updated = status.updated {
                Label("Updated \(updated.formatted(date: .omitted, time: .standard)). The number on each row is how many pull requests GitHub found.",
                      systemImage: "checkmark.circle.fill").foregroundStyle(.green)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                Menu("Add filter") {
                    Button("Open PRs in a repo…") { repo = ""; askingForRepo = true }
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
        .alert("Which repository?", isPresented: $askingForRepo) {
            TextField("owner/repo", text: $repo)
            Button("Add") {
                // accept a pasted URL too: https://github.com/owner/repo -> owner/repo
                let parts = repo.trimmingCharacters(in: .whitespacesAndNewlines)
                    .replacingOccurrences(of: "https://github.com/", with: "")
                    .split(separator: "/").prefix(2).map(String.init)
                guard parts.count == 2 else { return }
                add(parts[1], Filter.repoPreset(parts.joined(separator: "/")))
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Type it the way it appears in the GitHub address, for example apple/swift. Every open pull request in that repository becomes a sheet.")
        }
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
    @State private var tokenState = TokenState.none
    @State private var launchAtLogin = false
    @State private var launchAtLoginError: String?

    private enum TokenState: Equatable {
        case none, checking, connected(String), failed(String)
    }

    /// Asks GitHub who the saved token belongs to, so the user sees whether it works.
    private func checkToken() {
        guard let saved = Keychain.token() else {
            tokenState = Keychain.readWasBlocked
                ? .failed("macOS did not allow this app to read it. Paste the token and save it again.") : .none
            return
        }
        tokenState = .checking
        Task { @MainActor in
            do { tokenState = .connected(try await GitHub.login(token: saved)) }
            catch { tokenState = .failed(error.localizedDescription) }
        }
    }

    @ViewBuilder private var tokenStatusRow: some View {
        switch tokenState {
        case .none:
            Label("No token saved. Public repositories still work.", systemImage: "circle.dashed").foregroundStyle(.secondary)
        case .checking:
            Label("Checking the token with GitHub…", systemImage: "arrow.triangle.2.circlepath").foregroundStyle(.secondary)
        case .connected(let login):
            Label("Connected as @\(login). Token saved in your Keychain.", systemImage: "checkmark.circle.fill").foregroundStyle(.green)
        case .failed(let reason):
            Label("Token saved, but it does not work: \(reason)", systemImage: "xmark.octagon.fill").foregroundStyle(.red)
        }
    }

    var body: some View {
        Form {
            Section("GitHub") {
                HStack {
                    SecureField(tokenState == .none ? "Paste a personal access token" : "Paste a new token to replace the saved one",
                                text: $token)
                    Button("Save") {
                        // a token pasted with a stray space or newline would look "invalid or expired"
                        let trimmed = token.trimmingCharacters(in: .whitespacesAndNewlines)
                        if Keychain.setToken(trimmed) { checkToken() }
                        else { tokenState = .failed("could not write to your Keychain.") }
                        token = ""
                        tokenChanged()
                    }
                    .disabled(token.isEmpty)
                    Button("Remove") {
                        Keychain.setToken(nil)
                        tokenState = .none
                        tokenChanged()
                    }
                    .disabled(tokenState == .none)
                }
                tokenStatusRow.fixedSize(horizontal: false, vertical: true)
                Text("Read-only access to pull requests is enough. The field empties after saving; the line above shows the result.")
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
                    do {
                        try on ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
                        launchAtLoginError = nil
                    } catch {
                        launchAtLoginError = "Could not change this: \(error.localizedDescription) Move the app to Applications and try again."
                    }
                    launchAtLogin = SMAppService.mainApp.status == .enabled
                }))
                if let launchAtLoginError {
                    Text(launchAtLoginError).font(.callout).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
                }
                Text("If both icons are hidden, open On My Desk again from Applications to get back here.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .onAppear {
            checkToken()
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}
