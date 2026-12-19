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

/// The settings window (⌘,): tabs in its toolbar, as in other Mac apps, each as tall as its content.
final class SettingsWindowController: NSWindowController {
    init() {
        let tabs = NSTabViewController()
        tabs.tabStyle = .toolbar
        tabs.addTabViewItem(Self.tab(String(localized: "Allgemein"), symbol: "gearshape", GeneralSettings()))
        tabs.addTabViewItem(Self.tab(String(localized: "Darstellung (Einstellungen)"), symbol: "tablecells",
                                     AppearanceSettings()))
        let window = NSWindow(contentViewController: tabs)
        window.styleMask = [.titled, .closable]
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.tabbingMode = .disallowed
        super.init(window: window)
        window.center()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private static func tab(_ title: String, symbol: String, _ view: some View) -> NSTabViewItem {
        let host = NSHostingController(rootView: view)
        host.sizingOptions = .preferredContentSize
        host.title = title
        let item = NSTabViewItem(viewController: host)
        item.label = title
        item.image = NSImage(systemSymbolName: symbol, accessibilityDescription: title)
        return item
    }
}

/// A tab of the settings, as wide as all of them and as tall as its content, so that
/// nothing scrolls and no scroller appears.
private struct SettingsTab<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        Form { content }
            .formStyle(.grouped)
            .scrollDisabled(true)
            .frame(width: 520)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A short explanation below a setting.
private struct SettingsFooter: View {
    let text: LocalizedStringKey

    init(_ text: LocalizedStringKey) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.callout)
            .foregroundStyle(.secondary)
    }
}

private struct GeneralSettings: View {
    @AppStorage(DefaultAppPermission.refusedKey) private var refused = ""
    @State private var delimiter = CopyDelimiter.preferred
    @State private var completion = CellCompletion.isOn
    @State private var closesResults = SQLResults.closesWithoutAsking

    var body: some View {
        SettingsTab {
            Section {
                DefaultAppSettingsRow()
            } footer: {
                if !DefaultAppPermission.isGranted(refused: refused) {
                    DefaultAppInstructions()
                        .font(.callout)
                        .foregroundStyle(.secondary)
                } else if !DefaultAppOffer.isInstalled {
                    SettingsFooter("Um Semikolon als Standard festzulegen, muss die App im Ordner „Programme“ liegen.")
                }
            }
            Section {
                Picker("Kopieren mit", selection: $delimiter) {
                    Text("Tabulator").tag(CopyDelimiter.tab)
                    Text("Semikolon").tag(CopyDelimiter.semicolon)
                    Text("Komma").tag(CopyDelimiter.comma)
                    Text("wie im Dokument").tag(CopyDelimiter.document)
                }
                .onChange(of: delimiter) { _, value in CopyDelimiter.preferred = value }
                Toggle("Beim Tippen Eingaben aus der Spalte ergänzen", isOn: $completion)
                    .onChange(of: completion) { _, value in CellCompletion.isOn = value }
                Toggle("Unveränderte Abfrageergebnisse ohne Rückfrage schließen", isOn: $closesResults)
                    .onChange(of: closesResults) { _, value in SQLResults.closesWithoutAsking = value }
            }
        }
    }
}

private struct AppearanceSettings: View {
    @State private var style = TableStyle.preferred
    @State private var labels = ColumnLabels.preferred
    /// Empty is the system font.
    @State private var family = TableStyle.preferredFamily ?? ""
    @State private var scrollBars = ScrollBars.preferred
    /// Zero follows the style.
    @State private var size = TableStyle.preferredSize ?? 0
    @State private var shading = TableStyle.shadesRows
    @State private var marksChanges = TableStyle.highlightsChanges
    @State private var marksRow = TableStyle.highlightsRow
    @State private var marksColumn = TableStyle.highlightsColumn

    /// Every installed family; hidden system families are left out.
    private let families = NSFontManager.shared.availableFontFamilies.filter { !$0.hasPrefix(".") }

    var body: some View {
        SettingsTab {
            Section {
                Picker("Tabellenstil", selection: $style) {
                    Text("Standard").tag(TableStyle.standard)
                    Text("Kompakt").tag(TableStyle.compact)
                }
                .onChange(of: style) { _, value in TableStyle.preferred = value }
                Picker("Spaltentitel", selection: $labels) {
                    Text("Zahlen (0, 1, 2)").tag(ColumnLabels.numbers)
                    Text("Buchstaben (A, B, C)").tag(ColumnLabels.letters)
                }
                .onChange(of: labels) { _, value in ColumnLabels.preferred = value }
            } footer: {
                SettingsFooter("Stil und Spaltentitel lassen sich im Menü Darstellung für ein einzelnes Fenster ändern.")
            }
            Section {
                Picker("Schrift", selection: $family) {
                    Text("Systemschrift").tag("")
                    Divider()
                    ForEach(families, id: \.self) {
                        Text(verbatim: NSFontManager.shared.localizedName(forFamily: $0, face: nil)).tag($0)
                    }
                }
                .onChange(of: family) { _, value in TableStyle.preferredFamily = value.isEmpty ? nil : value }
                Picker("Schriftgröße", selection: $size) {
                    Text("nach Tabellenstil").tag(0)
                    Divider()
                    ForEach(Array(TableStyle.sizes), id: \.self) { Text(verbatim: "\($0)").tag($0) }
                }
                .onChange(of: size) { _, value in
                    if (TableStyle.preferredSize ?? 0) != value { TableStyle.preferredSize = value == 0 ? nil : value }
                }
                Toggle("Zeilen abwechselnd schattieren", isOn: $shading)
                    .onChange(of: shading) { _, value in TableStyle.shadesRows = value }
                Toggle("Änderungen hervorheben", isOn: $marksChanges)
                    .onChange(of: marksChanges) { _, value in TableStyle.highlightsChanges = value }
                Toggle("Zeile der aktuellen Zelle hervorheben", isOn: $marksRow)
                    .onChange(of: marksRow) { _, value in TableStyle.highlightsRow = value }
                Toggle("Spalte der aktuellen Zelle hervorheben", isOn: $marksColumn)
                    .onChange(of: marksColumn) { _, value in TableStyle.highlightsColumn = value }
                Picker("Rollbalken", selection: $scrollBars) {
                    Text("immer anzeigen").tag(ScrollBars.always)
                    Text("wie in den Systemeinstellungen").tag(ScrollBars.system)
                }
                .onChange(of: scrollBars) { _, value in ScrollBars.preferred = value }
            }
        }
        // The size also changes from the View menu.
        .onReceive(NotificationCenter.default.publisher(for: TableStyle.preferenceDidChange)) { _ in
            size = TableStyle.preferredSize ?? 0
            marksChanges = TableStyle.highlightsChanges
        }
    }
}
