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

/// The choices for a pivot table, with a note on how big the result gets.
final class PivotOptions: NSObject {
    static let columnLimit = 500

    let view: NSView
    private let rows = NSPopUpButton(frame: .zero, pullsDown: false)
    private let moreRows = NSPopUpButton(frame: .zero, pullsDown: false)
    private let across = NSPopUpButton(frame: .zero, pullsDown: false)
    private let values = NSPopUpButton(frame: .zero, pullsDown: false)
    private let function = NSPopUpButton(frame: .zero, pullsDown: false)
    private let totals = NSButton(checkboxWithTitle: String(localized: "Summen"), target: nil, action: nil)
    private let note = NSTextField(wrappingLabelWithString: "")
    private let records: [[String]]
    private var distinct: [Int: Int] = [:]
    /// The function chosen before the values were set to counting.
    private var remembered = Pivot.Function.sum.rawValue
    /// Told when the choices change, to enable or disable the button of the dialog.
    var onChange: ((Bool) -> Void)?

    var setup: Pivot.Setup {
        var chosen = [rows.indexOfSelectedItem]
        if moreRows.indexOfSelectedItem > 0 { chosen.append(moreRows.indexOfSelectedItem - 1) }
        let valueColumn = values.indexOfSelectedItem > 0 ? values.indexOfSelectedItem - 1 : nil
        return Pivot.Setup(rows: chosen, columns: across.indexOfSelectedItem > 0 ? across.indexOfSelectedItem - 1 : nil,
                           values: valueColumn, function: valueColumn == nil ? .count : (Pivot.Function(rawValue: function.indexOfSelectedItem) ?? .count),
                           totals: totals.state == .on)
    }

    init(titles: [String], records: [[String]], selected: Int) {
        self.records = records
        let none = String(localized: "(keine)")
        let count = String(localized: "(Zeilen zählen)")
        let grid = NSGridView(views: [
            [NSTextField(labelWithString: String(localized: "Zeilen:")), rows],
            [NSTextField(labelWithString: String(localized: "Dann nach:")), moreRows],
            [NSTextField(labelWithString: String(localized: "Spalten:")), across],
            [NSTextField(labelWithString: String(localized: "Werte:")), values],
            [NSTextField(labelWithString: String(localized: "Rechenart:")), function],
            [NSGridCell.emptyContentView, totals],
            [NSGridCell.emptyContentView, note],
        ])
        grid.rowAlignment = .firstBaseline
        grid.column(at: 0).xPlacement = .trailing
        grid.rowSpacing = 8
        grid.frame = NSRect(x: 0, y: 0, width: 400, height: 215)
        view = grid
        super.init()
        // Titles may repeat; the menus keep every one.
        for title in titles { rows.menu?.addItem(NSMenuItem(title: title, action: nil, keyEquivalent: "")) }
        for popup in [moreRows, across] {
            popup.addItem(withTitle: none)
            for title in titles { popup.menu?.addItem(NSMenuItem(title: title, action: nil, keyEquivalent: "")) }
        }
        values.addItem(withTitle: count)
        for title in titles { values.menu?.addItem(NSMenuItem(title: title, action: nil, keyEquivalent: "")) }
        for item in Pivot.Function.allCases { function.addItem(withTitle: item.title) }
        rows.selectItem(at: min(selected, titles.count - 1))
        function.selectItem(at: Pivot.Function.sum.rawValue)
        totals.state = .on
        note.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        note.textColor = .secondaryLabelColor
        note.preferredMaxLayoutWidth = 260
        note.maximumNumberOfLines = 3
        for popup in [rows, moreRows, across, values, function] {
            popup.target = self
            popup.action = #selector(changed)
            popup.widthAnchor.constraint(lessThanOrEqualToConstant: 240).isActive = true
        }
        totals.target = self
        totals.action = #selector(changed)
        update()
    }

    @objc private func changed() { update() }

    private func distinctCount(of column: Int) -> Int {
        if let known = distinct[column] { return known }
        var seen = Set<String>()
        for record in records {
            seen.insert(column < record.count ? record[column] : "")
            if seen.count > Self.columnLimit * 20 { break }
        }
        distinct[column] = seen.count
        return seen.count
    }

    private func update() {
        let setup = setup
        // Without a column of values, records are counted.
        if setup.values == nil, function.isEnabled {
            remembered = function.indexOfSelectedItem
            function.selectItem(at: Pivot.Function.count.rawValue)
        } else if setup.values != nil, !function.isEnabled {
            function.selectItem(at: remembered)
        }
        function.isEnabled = setup.values != nil
        var allowed = true
        var lines: [String] = []
        if let column = setup.columns {
            let count = distinctCount(of: column)
            if count > Self.columnLimit {
                allowed = false
                lines.append(String(localized: "Diese Spalte hat über \(Self.columnLimit) verschiedene Werte, zu viele für Spalten."))
            } else {
                lines.append(String(localized: "\(count) Spalten aus den Werten"))
            }
        }
        if setup.rows.count == 2, setup.rows[0] == setup.rows[1] {
            allowed = false
            lines.append(String(localized: "Die beiden Zeilenspalten sind dieselbe."))
        }
        note.stringValue = lines.joined(separator: "\n")
        onChange?(allowed)
    }
}

extension TableWindowController {
    /// A pivot table of the rows as shown, as a new table.
    @objc func makePivotTable(_ sender: Any?) {
        guard let window, let sheet, let document = csvDocument else { return }
        sheet.commitEditing()
        let titles = columnTitles
        let records = (0..<sheet.dataRows).map { document.rows[sheet.record(ofRow: $0)] }
        let options = PivotOptions(titles: titles, records: records, selected: sheet.selectedColumns.first ?? 0)
        let alert = NSAlert()
        alert.messageText = String(localized: "Pivot-Tabelle")
        alert.informativeText = sheet.isFiltered
            ? String(localized: "Ausgewertet werden die Zeilen, die der Filter zeigt. Das Ergebnis öffnet sich als neue Tabelle.")
            : String(localized: "Das Ergebnis öffnet sich als neue Tabelle.")
        alert.accessoryView = options.view
        let create = alert.addButton(withTitle: String(localized: "Erstellen"))
        alert.addButton(withTitle: String(localized: "Abbrechen"))
        options.onChange = { create.isEnabled = $0 }
        alert.beginSheetModal(for: window) { [weak self] response in
            guard response == .alertFirstButtonReturn, let self, let document = self.csvDocument else { return }
            let table = Pivot.build(records: records, names: titles, setup: options.setup)
            let base = (document.displayName as NSString).deletingPathExtension
            let result = CSVDocument.result(header: table[0], rows: Array(table.dropFirst()),
                                            title: "\(String(localized: "Pivot-Tabelle")) – \(base)", like: document)
            NSDocumentController.shared.addDocument(result)
            result.makeWindowControllers()
            result.showWindows()
            if !SQLResults.closesWithoutAsking { result.updateChangeCount(.changeDone) }
        }
    }
}
