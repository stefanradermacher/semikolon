// Copyright 2026 Stefan Radermacher
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
//     http://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Offers to make Semikolon the default app for tables – rarely and only once it is really in use:
/// - never before it was used on three different days,
/// - at most twice, the second time 30 days and three more days of use after the first,
/// - never again once it was the default (switching back was a deliberate choice),
/// - only when it is installed in an Applications folder.
@MainActor
enum DefaultAppOffer {
    static let requiredUsageDays = 3
    static let repeatAfter: TimeInterval = 30 * 24 * 60 * 60
    static let maxOffers = 2

    private enum Key {
        static let usageDays = "defaultApp.usageDays"
        static let lastUsageDay = "defaultApp.lastUsageDay"
        static let offerCount = "defaultApp.offerCount"
        static let lastOfferDate = "defaultApp.lastOfferDate"
        static let usageDaysAtLastOffer = "defaultApp.usageDaysAtLastOffer"
        static let wasDefault = "defaultApp.wasDefault"
        /// The app each type had before, as type identifier → app path, to go back to it.
        static let previousApps = "defaultApp.previousApps"
    }

    private static var defaults: UserDefaults { .standard }
    /// Only one window per app session shows the offer.
    private static var offeredThisSession = false

    // MARK: State of the system

    /// CSV and TSV are one thing to the user: tables. macOS knows two types.
    private static let types: [UTType] = [.commaSeparatedText, .tabSeparatedText]

    /// The app that opens a type now.
    private static func application(for type: UTType) -> URL? { NSWorkspace.shared.urlForApplication(toOpen: type) }

    private static func hasDefault(_ type: UTType) -> Bool { application(for: type).map(isSemikolon) ?? false }

    static var isDefaultForAll: Bool { types.allSatisfy(hasDefault) }

    static var isDefaultForAny: Bool { types.contains(where: hasDefault) }

    /// The apps that open tables now, by name; one if it is the same for both types.
    static var currentNames: Set<String> { Set(types.compactMap { application(for: $0).map(name(of:)) }) }

    /// CSV is the type that matters most; the offer goes by it.
    static var isDefault: Bool { hasDefault(.commaSeparatedText) }

    /// A copy outside the Applications folders (e.g. a build folder) must not become the default.
    static var isInstalled: Bool {
        let path = Bundle.main.bundleURL.resolvingSymlinksInPath().path
        let folders = FileManager.default.urls(for: .applicationDirectory, in: [.localDomainMask, .userDomainMask])
        return folders.contains { path.hasPrefix($0.resolvingSymlinksInPath().path + "/") }
    }

    nonisolated static func isSemikolon(_ app: URL) -> Bool {
        Bundle(url: app)?.bundleIdentifier == Bundle.main.bundleIdentifier
    }

    /// macOS asks the user to confirm each type, one dialog after the other. Types Semikolon
    /// already has are skipped, and a single "keep" ends the whole run.
    static func makeDefault() async {
        var previous = previousApps
        for type in types where !hasDefault(type) {
            if let current = application(for: type) { previous[type.identifier] = current.path }
            await DefaultAppPermission.setDefault(Bundle.main.bundleURL, for: type)
            guard hasDefault(type) else { break }
        }
        defaults.set(previous, forKey: Key.previousApps)
        if isDefaultForAny { defaults.set(true, forKey: Key.wasDefault) }
    }

    /// Gives the types back to the app they had before, or to Numbers or TextEdit if that is
    /// unknown or gone. macOS cannot remove a default, only set another one.
    static func restore() async {
        var previous = previousApps
        for type in types where hasDefault(type) {
            guard let app = restoreApplication(for: type) else { continue }
            await DefaultAppPermission.setDefault(app, for: type)
            guard !hasDefault(type) else { break }
            previous[type.identifier] = nil
        }
        defaults.set(previous, forKey: Key.previousApps)
    }

    private static func restoreApplication(for type: UTType) -> URL? {
        if let path = previousApps[type.identifier], FileManager.default.fileExists(atPath: path) {
            return URL(fileURLWithPath: path)
        }
        return ["com.apple.Numbers", "com.apple.iWork.Numbers", "com.apple.TextEdit"].lazy
            .compactMap { NSWorkspace.shared.urlForApplication(withBundleIdentifier: $0) }
            .first
    }

    private static var previousApps: [String: String] {
        defaults.dictionary(forKey: Key.previousApps) as? [String: String] ?? [:]
    }

    static func name(of application: URL) -> String {
        let name = FileManager.default.displayName(atPath: application.path)
        return name.hasSuffix(".app") ? String(name.dropLast(4)) : name
    }

    // MARK: Usage and offers

    /// Counts the days on which Semikolon was used.
    static func recordUsage() {
        let today = Date.now.formatted(.iso8601.year().month().day())
        guard defaults.string(forKey: Key.lastUsageDay) != today else { return }
        defaults.set(today, forKey: Key.lastUsageDay)
        defaults.set(defaults.integer(forKey: Key.usageDays) + 1, forKey: Key.usageDays)
    }

    /// Returns true if the offer should be shown now, and records that it was shown.
    static func claimOffer() -> Bool {
        guard !offeredThisSession, shouldOffer() else { return false }
        offeredThisSession = true
        defaults.set(defaults.integer(forKey: Key.offerCount) + 1, forKey: Key.offerCount)
        defaults.set(Date.now, forKey: Key.lastOfferDate)
        defaults.set(defaults.integer(forKey: Key.usageDays), forKey: Key.usageDaysAtLastOffer)
        return true
    }

    private static func shouldOffer() -> Bool {
        if isDefault {
            defaults.set(true, forKey: Key.wasDefault)
            return false
        }
        guard isInstalled, DefaultAppPermission.isGranted(), !defaults.bool(forKey: Key.wasDefault) else { return false }

        let usageDays = defaults.integer(forKey: Key.usageDays)
        switch defaults.integer(forKey: Key.offerCount) {
        case 0:
            return usageDays >= requiredUsageDays
        case ..<maxOffers:
            guard let last = defaults.object(forKey: Key.lastOfferDate) as? Date else { return false }
            let newUsageDays = usageDays - defaults.integer(forKey: Key.usageDaysAtLastOffer)
            return Date.now.timeIntervalSince(last) >= repeatAfter && newUsageDays >= requiredUsageDays
        default:
            return false
        }
    }

    /// Records the day of use and, when due, shows the offer below the title bar of the window.
    static func offerIfDue(in window: NSWindow) {
        recordUsage()
        guard claimOffer() else { return }
        let accessory = NSTitlebarAccessoryViewController()
        accessory.layoutAttribute = .bottom
        accessory.view = NSHostingView(rootView: DefaultAppBanner { [weak accessory] in
            accessory?.removeFromParent()
        })
        accessory.view.frame.size.height = accessory.view.fittingSize.height
        window.addTitlebarAccessoryViewController(accessory)
    }
}

/// Unobtrusive bar below the title bar of a window.
struct DefaultAppBanner: View {
    let onClose: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: "tablecells")
                .foregroundStyle(.secondary)
            Text("Semikolon als Standard-App für CSV- und TSV-Dateien verwenden?")
                .lineLimit(1)
            Spacer(minLength: 8)
            Button("Als Standard festlegen") {
                Task {
                    await DefaultAppOffer.makeDefault()
                    DefaultAppPermission.explainIfRefused()
                    onClose()
                }
            }
            .help("macOS fragt für CSV und TSV einzeln nach; lehnst du einmal ab, fragt Semikolon nicht weiter")
            Button("Nicht jetzt", action: onClose)
        }
        .controlSize(.small)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(.bar)
    }
}

/// The row of the settings: who opens tables now, and the buttons to change that, in one line.
struct DefaultAppSettingsRow: View {
    @AppStorage(DefaultAppPermission.refusedKey) private var refused = ""
    @State private var summary = Summary.current

    var body: some View {
        LabeledContent("Standard-App für CSV und TSV") {
            HStack {
                if summary.isAll {
                    Label { Text(verbatim: "Semikolon") } icon: { Image(systemName: "checkmark") }
                } else {
                    Text(summary.text)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    if DefaultAppPermission.isGranted(refused: refused) {
                        Button(summary.hasSemikolon ? "Festlegen" : "Als Standard festlegen") {
                            Task {
                                await DefaultAppOffer.makeDefault()
                                summary = .current
                            }
                        }
                        .disabled(!DefaultAppOffer.isInstalled)
                        .help("macOS fragt für CSV und TSV einzeln nach; lehnst du einmal ab, fragt Semikolon nicht weiter")
                    }
                }
                if summary.hasSemikolon, DefaultAppPermission.isGranted(refused: refused) {
                    Button("Zurücksetzen") {
                        Task {
                            await DefaultAppOffer.restore()
                            summary = .current
                        }
                    }
                    .help("Gibt CSV und TSV wieder den Apps, die sie vorher hatten, sonst Numbers oder TextEdit")
                }
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            summary = .current
        }
    }

    private struct Summary {
        var isAll = false
        var hasSemikolon = false
        var text: String

        @MainActor static var current: Summary {
            if DefaultAppOffer.isDefaultForAll { return Summary(isAll: true, hasSemikolon: true, text: "Semikolon") }
            if DefaultAppOffer.isDefaultForAny {
                return Summary(hasSemikolon: true, text: String(localized: "Teilweise"))
            }
            let names = DefaultAppOffer.currentNames
            return Summary(text: names.count == 1 ? names.first! : String(localized: "Verschiedene Apps"))
        }
    }
}
