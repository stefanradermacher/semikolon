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

/// The window of one document: the grid with the status bar below it.
final class TableWindowController: NSWindowController, NSMenuItemValidation {
    private var sheet: SheetView?
    private let statusBar = StatusBar()
    /// Chosen in the View menu for this window; nil follows the preference.
    private var chosenStyle: TableStyle?

    private var style: TableStyle { chosenStyle ?? .preferred }
    /// Chosen in the View menu for this window; nil follows the preference.
    private var chosenLabels: ColumnLabels?
    private var columnLabels: ColumnLabels { chosenLabels ?? .preferred }
    private var look: TableLook { TableLook(style: style, family: TableStyle.preferredFamily) }

    private var csvDocument: CSVDocument? { document as? CSVDocument }

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1000, height: 640),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered, defer: true)
        window.minSize = NSSize(width: 480, height: 240)
        window.isReleasedWhenClosed = false
        super.init(window: window)
        shouldCascadeWindows = true
        window.center()
        NotificationCenter.default.addObserver(self, selector: #selector(applyStyle),
                                               name: TableStyle.preferenceDidChange, object: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func makeSheet(for document: CSVDocument) -> SheetView {
        let sheet = SheetView(document: document, style: look)
        let content = NSView(frame: NSRect(x: 0, y: 0, width: 1000, height: 640))
        sheet.frame = NSRect(x: 0, y: StatusBar.height, width: 1000, height: 640 - StatusBar.height)
        sheet.autoresizingMask = [.width, .height]
        statusBar.frame = NSRect(x: 0, y: 0, width: 1000, height: StatusBar.height)
        statusBar.autoresizingMask = [.width, .maxYMargin]
        content.addSubview(sheet)
        content.addSubview(statusBar)
        let size = window?.contentLayoutRect.size ?? content.frame.size
        window?.contentView = content
        window?.setContentSize(size)
        window?.initialFirstResponder = sheet.cellsView
        sheet.selectionChanged = { [weak self, weak sheet] in
            guard let self, let sheet, let document = self.csvDocument else { return }
            self.statusBar.update(document: document, sheet: sheet)
        }
        sheet.columnLabels = columnLabels
        self.sheet = sheet
        return sheet
    }

    // MARK: Showing the table

    /// Builds the grid anew, after opening or reverting.
    func reload() {
        guard let document = csvDocument else { return }
        let sheet = sheet ?? makeSheet(for: document)
        sheet.reload()
        window?.makeFirstResponder(sheet.cellsView)
    }

    func cellChanged() { sheet?.cellChanged() }

    func structureChanged(columns: CSVDocument.ColumnChange, select: CSVDocument.Selection?) {
        sheet?.structureChanged(columns: columns, select: select)
    }

    func commitEditing() { sheet?.commitEditing() }

    // MARK: Style

    @objc private func applyStyle() {
        sheet?.setStyle(look)
        sheet?.columnLabels = columnLabels
    }

    @objc func useColumnNumbers(_ sender: Any?) {
        chosenLabels = .numbers
        applyStyle()
    }

    @objc func useColumnLetters(_ sender: Any?) {
        chosenLabels = .letters
        applyStyle()
    }

    @objc func useStandardStyle(_ sender: Any?) {
        chosenStyle = .standard
        applyStyle()
    }

    @objc func useCompactStyle(_ sender: Any?) {
        chosenStyle = .compact
        applyStyle()
    }

    // MARK: Rows and columns

    /// New rows and columns go next to the selection, as many as are selected.
    @objc func insertRowAbove(_ sender: Any?) {
        guard let document = csvDocument, let sheet else { return }
        sheet.commitEditing()
        let records = sheet.selectedRecords
        document.insertRows(at: records.first ?? sheet.headerOffset, count: max(records.count, 1))
    }

    @objc func insertRowBelow(_ sender: Any?) {
        guard let document = csvDocument, let sheet else { return }
        sheet.commitEditing()
        let records = sheet.selectedRecords
        let fallback = sheet.selectedRowRange.lowerBound < 0 ? sheet.headerOffset : document.rows.count
        document.insertRows(at: records.last.map { $0 + 1 } ?? fallback, count: max(records.count, 1))
    }

    @objc func insertColumnLeft(_ sender: Any?) {
        guard let document = csvDocument, let sheet else { return }
        sheet.commitEditing()
        let columns = sheet.selectedColumns
        document.insertColumns(at: columns.first ?? 0, count: max(columns.count, 1))
    }

    @objc func insertColumnRight(_ sender: Any?) {
        guard let document = csvDocument, let sheet else { return }
        sheet.commitEditing()
        let columns = sheet.selectedColumns
        document.insertColumns(at: columns.last.map { $0 + 1 } ?? document.columnCount, count: max(columns.count, 1))
    }

    @objc func deleteSelectedRows(_ sender: Any?) {
        guard let sheet else { return }
        csvDocument?.deleteRows(sheet.selectedRecords)
    }

    @objc func deleteSelectedColumns(_ sender: Any?) {
        guard let sheet else { return }
        csvDocument?.deleteColumns(sheet.selectedColumns)
    }

    @objc func moveRowsUp(_ sender: Any?) {
        guard let sheet, let first = sheet.selectedRecords.first else { return }
        csvDocument?.moveRows(sheet.selectedRecords, to: max(first - 1, sheet.headerOffset))
    }

    @objc func moveRowsDown(_ sender: Any?) {
        guard let document = csvDocument, let sheet, let last = sheet.selectedRecords.last else { return }
        document.moveRows(sheet.selectedRecords, to: min(last + 2, document.rows.count))
    }

    @objc func moveColumnsLeft(_ sender: Any?) {
        guard let sheet, let first = sheet.selectedColumns.first else { return }
        csvDocument?.moveColumns(sheet.selectedColumns, to: max(first - 1, 0))
    }

    @objc func moveColumnsRight(_ sender: Any?) {
        guard let document = csvDocument, let sheet, let last = sheet.selectedColumns.last else { return }
        document.moveColumns(sheet.selectedColumns, to: min(last + 2, document.columnCount))
    }

    /// Whole columns if columns are selected, else the rows of the selection.
    @objc func duplicateSelection(_ sender: Any?) {
        guard let sheet else { return }
        if sheet.selection.kind == .columns {
            csvDocument?.duplicateColumns(sheet.selectedColumns)
        } else {
            csvDocument?.duplicateRows(sheet.selectedRecords)
        }
    }

    /// The data records the dialogs show as examples.
    private var exampleRecords: [[String]] {
        guard let document = csvDocument, let sheet else { return [] }
        return Array(document.rows.dropFirst(sheet.headerOffset).prefix(50))
    }

    @objc func splitSelectedColumn(_ sender: Any?) {
        sheet?.commitEditing()
        guard let window, let column = sheet?.selectedColumns.first else { return }
        let values = exampleRecords.compactMap { column < $0.count && !$0[column].isEmpty ? $0[column] : nil }
        ColumnDialog.split(column: values, in: window) { [weak self] separator in
            self?.csvDocument?.splitColumn(column, by: separator)
        }
    }

    @objc func joinSelectedColumns(_ sender: Any?) {
        sheet?.commitEditing()
        guard let window, let columns = sheet?.selectedColumns, columns.count > 1 else { return }
        let rows = exampleRecords.map { record in columns.compactMap { $0 < record.count ? record[$0] : nil } }
        ColumnDialog.join(rows: rows, in: window) { [weak self] separator in
            self?.csvDocument?.joinColumns(columns, with: separator)
        }
    }

    @objc func toggleHeaderRow(_ sender: Any?) {
        guard let document = csvDocument else { return }
        sheet?.commitEditing()
        document.setHeaderRow(!document.hasHeaderRow)
        reload()
    }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(useColumnNumbers(_:)):
            item.state = columnLabels == .numbers ? .on : .off
            return true
        case #selector(useColumnLetters(_:)):
            item.state = columnLabels == .letters ? .on : .off
            return true
        case #selector(useStandardStyle(_:)):
            item.state = style == .standard ? .on : .off
            return true
        case #selector(useCompactStyle(_:)):
            item.state = style == .compact ? .on : .off
            return true
        case #selector(toggleHeaderRow(_:)):
            item.state = csvDocument?.hasHeaderRow == true ? .on : .off
            return true
        // While a cell is edited, ⌘⌫ belongs to the text.
        case #selector(deleteSelectedRows(_:)):
            return sheet.map { !$0.isEditing && !$0.selectedRecords.isEmpty } ?? false
        case #selector(deleteSelectedColumns(_:)):
            return sheet.map { !$0.isEditing && !$0.selectedColumns.isEmpty } ?? false
        case #selector(moveRowsUp(_:)):
            return sheet.map { !$0.isEditing && ($0.selectedRecords.first ?? 0) > $0.headerOffset } ?? false
        case #selector(moveRowsDown(_:)):
            return sheet.map { !$0.isEditing && $0.selectedRecords.last.map { $0 + 1 } ?? Int.max < (csvDocument?.rows.count ?? 0) } ?? false
        case #selector(moveColumnsLeft(_:)):
            return sheet.map { !$0.isEditing && ($0.selectedColumns.first ?? 0) > 0 } ?? false
        case #selector(moveColumnsRight(_:)):
            return sheet.map { !$0.isEditing && $0.selectedColumns.last.map { $0 + 1 } ?? Int.max < $0.dataColumns } ?? false
        case #selector(duplicateSelection(_:)):
            let columns = sheet?.selection.kind == .columns
            item.title = columns ? String(localized: "Spalten duplizieren") : String(localized: "Zeilen duplizieren")
            return sheet.map { !$0.isEditing && !(columns ? $0.selectedColumns : $0.selectedRecords).isEmpty } ?? false
        case #selector(splitSelectedColumn(_:)):
            return sheet.map { !$0.isEditing && $0.selectedColumns.count == 1 } ?? false
        case #selector(joinSelectedColumns(_:)):
            return sheet.map { !$0.isEditing && $0.selectedColumns.count > 1 } ?? false
        default:
            return true
        }
    }
}
