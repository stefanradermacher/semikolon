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

/// The settings window (⌘,).
final class SettingsWindowController: NSWindowController {
    private let standard = NSButton(radioButtonWithTitle: String(localized: "Standard"), target: nil, action: nil)
    private let compact = NSButton(radioButtonWithTitle: String(localized: "Kompakt"), target: nil, action: nil)

    private let numbers = NSButton(radioButtonWithTitle: String(localized: "Zahlen (0, 1, 2)"), target: nil, action: nil)
    private let letters = NSButton(radioButtonWithTitle: String(localized: "Buchstaben (A, B, C)"), target: nil, action: nil)
    private let fonts = NSPopUpButton(frame: .zero, pullsDown: false)
    private let delimiters = NSPopUpButton(frame: .zero, pullsDown: false)
    private let scrollBars = NSPopUpButton(frame: .zero, pullsDown: false)
    private let completion = NSButton(checkboxWithTitle: String(localized: "Eingaben aus der Spalte ergänzen"), target: nil, action: nil)

    init() {
        let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable], backing: .buffered, defer: true)
        window.title = String(localized: "Einstellungen")
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.tabbingMode = .disallowed
        super.init(window: window)

        for button in [standard, compact] {
            button.target = self
            button.action = #selector(chooseStyle(_:))
        }
        // Radio buttons with their own action make their own group.
        for button in [numbers, letters] {
            button.target = self
            button.action = #selector(chooseLabels(_:))
        }
        // The system font first, then every installed family; hidden system families are left out.
        fonts.addItem(withTitle: String(localized: "Systemschrift"))
        fonts.menu?.addItem(.separator())
        for family in NSFontManager.shared.availableFontFamilies where !family.hasPrefix(".") {
            let entry = NSMenuItem(title: NSFontManager.shared.localizedName(forFamily: family, face: nil),
                                   action: nil, keyEquivalent: "")
            entry.representedObject = family
            fonts.menu?.addItem(entry)
        }
        fonts.target = self
        fonts.action = #selector(chooseFont(_:))
        fonts.widthAnchor.constraint(equalToConstant: 220).isActive = true

        for delimiter in CopyDelimiter.allCases {
            let title = switch delimiter {
            case .tab: String(localized: "Tabulator")
            case .semicolon: String(localized: "Semikolon")
            case .comma: String(localized: "Komma")
            case .document: String(localized: "wie im Dokument")
            }
            delimiters.addItem(withTitle: title)
            delimiters.lastItem?.representedObject = delimiter.rawValue
        }
        delimiters.target = self
        delimiters.action = #selector(chooseDelimiter(_:))
        delimiters.widthAnchor.constraint(equalToConstant: 220).isActive = true
        completion.target = self
        completion.action = #selector(chooseCompletion(_:))
        // In the order of the cases below.
        scrollBars.addItems(withTitles: [String(localized: "immer anzeigen"), String(localized: "wie in den Systemeinstellungen")])
        scrollBars.target = self
        scrollBars.action = #selector(chooseScrollBars(_:))
        scrollBars.widthAnchor.constraint(equalToConstant: 220).isActive = true

        let note = NSTextField(wrappingLabelWithString:
            String(localized: "Stil und Spaltentitel lassen sich im Menü Darstellung für ein einzelnes Fenster ändern."))
        note.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        note.textColor = .secondaryLabelColor
        note.preferredMaxLayoutWidth = 260

        let defaultApp = NSHostingView(rootView: DefaultAppSettings())
        let defaultAppLabel = NSTextField(labelWithString: String(localized: "Standard-App:"))

        let grid = NSGridView(views: [
            [NSTextField(labelWithString: String(localized: "Tabellenstil:")), standard],
            [NSGridCell.emptyContentView, compact],
            [NSTextField(labelWithString: String(localized: "Spaltentitel:")), numbers],
            [NSGridCell.emptyContentView, letters],
            [NSGridCell.emptyContentView, note],
            [NSTextField(labelWithString: String(localized: "Schrift:")), fonts],
            [NSTextField(labelWithString: String(localized: "Kopieren mit:")), delimiters],
            [NSTextField(labelWithString: String(localized: "Rollbalken:")), scrollBars],
            [NSTextField(labelWithString: String(localized: "Beim Tippen:")), completion],
            [defaultAppLabel, defaultApp],
        ])
        grid.column(at: 0).xPlacement = .trailing
        grid.rowAlignment = .firstBaseline
        grid.row(at: 2).topPadding = 12
        grid.row(at: 5).topPadding = 12
        grid.row(at: 6).topPadding = 12
        grid.row(at: 7).topPadding = 12
        grid.row(at: 8).topPadding = 12
        grid.row(at: 9).topPadding = 16
        // The hosted view has no baseline the grid could use.
        grid.row(at: 9).rowAlignment = .none
        grid.row(at: 9).yPlacement = .top
        grid.translatesAutoresizingMaskIntoConstraints = false
        let content = NSView()
        content.addSubview(grid)
        NSLayoutConstraint.activate([
            grid.topAnchor.constraint(equalTo: content.topAnchor, constant: 20),
            grid.bottomAnchor.constraint(equalTo: content.bottomAnchor, constant: -20),
            grid.leadingAnchor.constraint(equalTo: content.leadingAnchor, constant: 24),
            grid.trailingAnchor.constraint(equalTo: content.trailingAnchor, constant: -24),
        ])
        window.contentView = content
        window.setContentSize(content.fittingSize)
        window.center()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func showWindow(_ sender: Any?) {
        (TableStyle.preferred == .standard ? standard : compact).state = .on
        (ColumnLabels.preferred == .numbers ? numbers : letters).state = .on
        let index = fonts.indexOfItem(withRepresentedObject: TableStyle.preferredFamily)
        fonts.selectItem(at: TableStyle.preferredFamily != nil && index >= 0 ? index : 0)
        delimiters.selectItem(at: CopyDelimiter.allCases.firstIndex(of: .preferred) ?? 0)
        scrollBars.selectItem(at: ScrollBars.preferred == .always ? 0 : 1)
        completion.state = CellCompletion.isOn ? .on : .off
        super.showWindow(sender)
    }

    @objc private func chooseDelimiter(_ sender: NSPopUpButton) {
        let raw = sender.selectedItem?.representedObject as? String
        CopyDelimiter.preferred = raw.flatMap(CopyDelimiter.init) ?? .tab
    }

    @objc private func chooseCompletion(_ sender: NSButton) {
        CellCompletion.isOn = sender.state == .on
    }

    @objc private func chooseScrollBars(_ sender: NSPopUpButton) {
        ScrollBars.preferred = sender.indexOfSelectedItem == 1 ? .system : .always
    }

    @objc private func chooseFont(_ sender: NSPopUpButton) {
        TableStyle.preferredFamily = sender.selectedItem?.representedObject as? String
    }

    @objc private func chooseLabels(_ sender: NSButton) {
        ColumnLabels.preferred = sender === letters ? .letters : .numbers
    }

    @objc private func chooseStyle(_ sender: NSButton) {
        TableStyle.preferred = sender === compact ? .compact : .standard
    }
}
