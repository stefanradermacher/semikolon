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

/// The kinds of tables Semikolon offers to open by default.
enum TableFormat: String, CaseIterable, Identifiable {
    case csv, tsv

    var id: Self { self }

    var title: String {
        switch self {
        case .csv: "CSV"
        case .tsv: "TSV"
        }
    }

    var type: UTType {
        switch self {
        case .csv: .commaSeparatedText
        case .tsv: .tabSeparatedText
        }
    }

    /// The app that opens this format now.
    var currentApplication: URL? { NSWorkspace.shared.urlForApplication(toOpen: type) }

    var isSemikolonDefault: Bool { currentApplication.map(DefaultAppOffer.isSemikolon) ?? false }
}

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

    static var isDefaultForAll: Bool { TableFormat.allCases.allSatisfy(\.isSemikolonDefault) }

    static var isDefaultForAny: Bool { TableFormat.allCases.contains(where: \.isSemikolonDefault) }

    /// CSV is the format that matters most; the offer goes by it.
    static var isDefault: Bool { TableFormat.csv.isSemikolonDefault }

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
    static func makeDefault(for formats: [TableFormat] = TableFormat.allCases) async {
        var previous = previousApps
        for format in formats where !format.isSemikolonDefault {
            if let current = format.currentApplication { previous[format.type.identifier] = current.path }
            try? await NSWorkspace.shared.setDefaultApplication(at: Bundle.main.bundleURL, toOpen: format.type)
            guard format.isSemikolonDefault else { break }
        }
        defaults.set(previous, forKey: Key.previousApps)
        if isDefaultForAny { defaults.set(true, forKey: Key.wasDefault) }
    }

    /// Gives the formats back to the app they had before, or to Numbers or TextEdit if that is
    /// unknown or gone. macOS cannot remove a default, only set another one.
    static func restore(_ formats: [TableFormat] = TableFormat.allCases) async {
        var previous = previousApps
        for format in formats where format.isSemikolonDefault {
            guard let app = restoreApplication(for: format) else { continue }
            try? await NSWorkspace.shared.setDefaultApplication(at: app, toOpen: format.type)
            guard !format.isSemikolonDefault else { break }
            previous[format.type.identifier] = nil
        }
        defaults.set(previous, forKey: Key.previousApps)
    }

    /// The app a format goes back to.
    static func restoreApplication(for format: TableFormat) -> URL? {
        if let path = previousApps[format.type.identifier], FileManager.default.fileExists(atPath: path) {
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

    static func icon(of application: URL) -> NSImage {
        let icon = NSWorkspace.shared.icon(forFile: application.path)
        icon.size = NSSize(width: 16, height: 16)
        return icon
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
        guard isInstalled, !defaults.bool(forKey: Key.wasDefault) else { return false }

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

/// The part of the settings showing the current default app, with buttons to change it.
struct DefaultAppSettings: View {
    @State private var summary = Summary.current
    @State private var showsFormats = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                if summary.isAll {
                    Label { Text(verbatim: "Semikolon") } icon: { Image(systemName: "checkmark") }
                } else {
                    Text(summary.text)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Button("Als Standard festlegen") {
                        Task {
                            await DefaultAppOffer.makeDefault()
                            summary = .current
                        }
                    }
                    .disabled(!DefaultAppOffer.isInstalled)
                    .help("macOS fragt für CSV und TSV einzeln nach; lehnst du einmal ab, fragt Semikolon nicht weiter")
                }
            }
            HStack {
                Button("Zurücksetzen") {
                    Task {
                        await DefaultAppOffer.restore()
                        summary = .current
                    }
                }
                .disabled(!summary.hasSemikolon)
                .help("Gibt die Formate wieder den Apps, die sie vorher hatten, sonst Numbers oder TextEdit")
                Button("Anpassen …") { showsFormats = true }
                    .disabled(!DefaultAppOffer.isInstalled)
            }
            if !DefaultAppOffer.isInstalled {
                Text("Um Semikolon als Standard festzulegen, muss die App im Ordner „Programme“ liegen.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(width: 320, alignment: .leading)
        .sheet(isPresented: $showsFormats, onDismiss: { summary = .current }) {
            DefaultAppFormatsView()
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
            let formats = TableFormat.allCases
            let own = formats.filter(\.isSemikolonDefault).count
            if own == formats.count { return Summary(isAll: true, hasSemikolon: true, text: "Semikolon") }
            if own > 0 {
                return Summary(hasSemikolon: true, text: String(localized: "\(own) von \(formats.count) Formaten"))
            }
            let names = Set(formats.compactMap { $0.currentApplication.map(DefaultAppOffer.name(of:)) })
            return Summary(text: names.count == 1 ? names.first! : String(localized: "Verschiedene Apps"))
        }
    }
}

/// Sheet listing each format with the app that opens it.
struct DefaultAppFormatsView: View {
    @Environment(\.dismiss) private var dismiss
    /// Changes when a default was set, so the rows read the system again.
    @State private var generation = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Standard-App nach Format")
                .font(.headline)
            Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 8) {
                ForEach(TableFormat.allCases) { format in
                    GridRow {
                        Text(verbatim: format.title)
                            .fontWeight(.medium)
                        if let app = format.currentApplication {
                            Label {
                                Text(verbatim: DefaultAppOffer.name(of: app))
                            } icon: {
                                Image(nsImage: DefaultAppOffer.icon(of: app))
                            }
                        } else {
                            Text("Keine").foregroundStyle(.secondary)
                        }
                        if format.isSemikolonDefault {
                            let target = DefaultAppOffer.restoreApplication(for: format).map(DefaultAppOffer.name(of:)) ?? "TextEdit"
                            Button(String(localized: "Zurück zu \(target)")) {
                                Task {
                                    await DefaultAppOffer.restore([format])
                                    generation += 1
                                }
                            }
                            .controlSize(.small)
                            .gridColumnAlignment(.trailing)
                        } else {
                            Button("Semikolon verwenden") {
                                Task {
                                    await DefaultAppOffer.makeDefault(for: [format])
                                    generation += 1
                                }
                            }
                            .controlSize(.small)
                            .gridColumnAlignment(.trailing)
                        }
                    }
                }
            }
            .id(generation)
            Text("macOS fragt für jedes Format einzeln nach. Zurücksetzen gibt ein Format der App zurück, die es vorher hatte, sonst Numbers oder TextEdit.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Button("Alle Formate") {
                    Task {
                        await DefaultAppOffer.makeDefault()
                        generation += 1
                    }
                }
                .disabled(DefaultAppOffer.isDefaultForAll)
                Button("Alle zurücksetzen") {
                    Task {
                        await DefaultAppOffer.restore()
                        generation += 1
                    }
                }
                .disabled(!DefaultAppOffer.isDefaultForAny)
                Spacer()
                Button("Fertig") { dismiss() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 440)
        // The buttons in the app's frog green.
        .tint(Color("AccentColor"))
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            generation += 1
        }
    }
}
