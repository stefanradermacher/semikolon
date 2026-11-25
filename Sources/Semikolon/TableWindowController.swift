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

/// The window of one document: a table with row numbers and spreadsheet-style column names.
final class TableWindowController: NSWindowController, NSTableViewDataSource, NSTableViewDelegate, NSTextFieldDelegate, NSMenuItemValidation {
    private let tableView = NSTableView()
    private let font = NSFont.systemFont(ofSize: 13)
    private static let rowNumberID = NSUserInterfaceItemIdentifier("row")
    private static let cellID = NSUserInterfaceItemIdentifier("cell")

    private var csvDocument: CSVDocument? { document as? CSVDocument }

    /// With a header row, the first record is not a table row but the column titles.
    private var headerOffset: Int { csvDocument?.hasHeaderRow == true ? 1 : 0 }

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 900, height: 600),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered, defer: true)
        window.minSize = NSSize(width: 360, height: 200)
        window.isReleasedWhenClosed = false
        super.init(window: window)
        shouldCascadeWindows = true

        tableView.dataSource = self
        tableView.delegate = self
        tableView.style = .fullWidth
        tableView.usesAlternatingRowBackgroundColors = true
        tableView.gridStyleMask = [.solidVerticalGridLineMask, .solidHorizontalGridLineMask]
        tableView.columnAutoresizingStyle = .noColumnAutoresizing
        tableView.allowsColumnReordering = false
        tableView.allowsColumnSelection = true
        tableView.allowsMultipleSelection = true
        tableView.allowsColumnResizing = true
        tableView.rowHeight = 22

        let scrollView = NSScrollView()
        scrollView.documentView = tableView
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = true
        window.contentView = scrollView
        window.center()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    // MARK: Showing the table

    /// Builds the columns anew, after opening or reverting.
    func reload() {
        guard let document = csvDocument else { return }
        for column in tableView.tableColumns { tableView.removeTableColumn(column) }

        let numbers = NSTableColumn(identifier: Self.rowNumberID)
        numbers.title = ""
        numbers.width = 52
        numbers.minWidth = 40
        numbers.resizingMask = .userResizingMask
        tableView.addTableColumn(numbers)

        let sampleRows = document.rows.dropFirst(headerOffset).prefix(200)
        for index in 0..<document.columnCount {
            let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("c\(index)"))
            column.title = headerTitle(index)
            column.minWidth = 40
            let texts = sampleRows.map { index < $0.count ? $0[index] : "" } + [column.title]
            let widest = texts.map { ($0 as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0
            column.width = min(max(widest + 20, 64), 320)
            tableView.addTableColumn(column)
        }
        tableView.reloadData()
        updateSubtitle()
    }

    /// `row` is a record index of the document.
    func refresh(row: Int, column: Int) {
        if row < headerOffset {
            updateColumnTitles()
        } else {
            tableView.reloadData(forRowIndexes: IndexSet(integer: row - headerOffset), columnIndexes: IndexSet(integer: column + 1))
        }
    }

    /// The title of a data column: the header cell if there is a header row and the cell is not empty, else A, B, C …
    private func headerTitle(_ index: Int) -> String {
        guard headerOffset == 1, let document = csvDocument else { return CSV.columnName(index) }
        let title = document.cell(row: 0, column: index)
        return title.isEmpty ? CSV.columnName(index) : title
    }

    private func updateColumnTitles() {
        for column in tableView.tableColumns {
            if let index = dataColumn(of: column) { column.title = headerTitle(index) }
        }
        tableView.headerView?.needsDisplay = true
    }

    private func updateSubtitle() {
        guard let document = csvDocument, let window else { return }
        let rows = document.rows.count - headerOffset, columns = document.columnCount
        window.subtitle = String(localized: "\(rows) Zeilen × \(columns) Spalten · \(document.delimiterName)")
    }

    /// After rows or columns came, went or were restored: rebuilds what changed and selects the new ones.
    func structureChanged(select: CSVDocument.Selection?) {
        guard let document = csvDocument else { return }
        if tableView.tableColumns.count - 1 != document.columnCount {
            reload()
        } else {
            tableView.reloadData()
            updateColumnTitles()
            updateSubtitle()
        }
        tableView.deselectAll(nil)
        switch select {
        case .rows(let records)?:
            let rows = IndexSet(records.map { $0 - headerOffset }.filter { $0 >= 0 })
            tableView.selectRowIndexes(rows, byExtendingSelection: false)
            if let first = rows.first { tableView.scrollRowToVisible(first) }
        case .columns(let columns)?:
            tableView.selectColumnIndexes(IndexSet(columns.map { $0 + 1 }), byExtendingSelection: false)
        case nil:
            break
        }
    }

    // MARK: Rows and columns

    /// The selected columns as data indexes; the row number column does not count.
    private var selectedDataColumns: IndexSet {
        IndexSet(tableView.selectedColumnIndexes.filter { $0 > 0 }.map { $0 - 1 })
    }

    /// Without a selection, rows and columns come in at the start (above, left) or at the end (below, right).
    @objc func insertRowAbove(_ sender: Any?) {
        let rows = tableView.selectedRowIndexes
        csvDocument?.insertRows(at: (rows.first ?? 0) + headerOffset, count: max(rows.count, 1))
    }

    @objc func insertRowBelow(_ sender: Any?) {
        guard let document = csvDocument else { return }
        let rows = tableView.selectedRowIndexes
        document.insertRows(at: rows.last.map { $0 + 1 + headerOffset } ?? document.rows.count, count: max(rows.count, 1))
    }

    @objc func insertColumnLeft(_ sender: Any?) {
        let columns = selectedDataColumns
        csvDocument?.insertColumns(at: columns.first ?? 0, count: max(columns.count, 1))
    }

    @objc func insertColumnRight(_ sender: Any?) {
        guard let document = csvDocument else { return }
        let columns = selectedDataColumns
        document.insertColumns(at: columns.last.map { $0 + 1 } ?? document.columnCount, count: max(columns.count, 1))
    }

    @objc func deleteSelectedRows(_ sender: Any?) {
        csvDocument?.deleteRows(IndexSet(tableView.selectedRowIndexes.map { $0 + headerOffset }))
    }

    @objc func deleteSelectedColumns(_ sender: Any?) {
        csvDocument?.deleteColumns(selectedDataColumns)
    }

    @objc func toggleHeaderRow(_ sender: Any?) {
        guard let document = csvDocument else { return }
        document.setHeaderRow(!document.hasHeaderRow)
        reload()
    }

    @objc func validateMenuItem(_ item: NSMenuItem) -> Bool {
        switch item.action {
        case #selector(toggleHeaderRow(_:)):
            item.state = csvDocument?.hasHeaderRow == true ? .on : .off
            return true
        case #selector(deleteSelectedRows(_:)):
            return !tableView.selectedRowIndexes.isEmpty
        case #selector(deleteSelectedColumns(_:)):
            return !selectedDataColumns.isEmpty
        default:
            return true
        }
    }

    // MARK: Table data

    func numberOfRows(in tableView: NSTableView) -> Int { max(0, (csvDocument?.rows.count ?? 0) - headerOffset) }

    func tableView(_ tableView: NSTableView, viewFor tableColumn: NSTableColumn?, row: Int) -> NSView? {
        guard let tableColumn, let document = csvDocument else { return nil }
        let isNumber = tableColumn.identifier == Self.rowNumberID
        let identifier = isNumber ? Self.rowNumberID : Self.cellID

        let cell: NSTableCellView
        if let reused = tableView.makeView(withIdentifier: identifier, owner: nil) as? NSTableCellView {
            cell = reused
        } else {
            cell = NSTableCellView()
            cell.identifier = identifier
            let field = NSTextField()
            field.font = font
            field.isBordered = false
            field.drawsBackground = false
            field.isEditable = !isNumber
            field.isSelectable = !isNumber
            field.lineBreakMode = .byTruncatingTail
            field.cell?.usesSingleLineMode = true
            field.delegate = self
            field.translatesAutoresizingMaskIntoConstraints = false
            if isNumber {
                field.alignment = .right
                field.textColor = .secondaryLabelColor
            }
            cell.addSubview(field)
            cell.textField = field
            NSLayoutConstraint.activate([
                field.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 4),
                field.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -4),
                field.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            ])
        }
        if isNumber {
            cell.textField?.stringValue = String(row + 1)
        } else if let index = dataColumn(of: tableColumn) {
            cell.textField?.stringValue = document.cell(row: row + headerOffset, column: index)
        }
        return cell
    }

    private func dataColumn(of column: NSTableColumn) -> Int? {
        let name = column.identifier.rawValue
        return name.hasPrefix("c") ? Int(name.dropFirst()) : nil
    }

    // MARK: Editing

    func controlTextDidEndEditing(_ notification: Notification) {
        guard let field = notification.object as? NSTextField, let document = csvDocument else { return }
        let row = tableView.row(for: field), column = tableView.column(for: field)
        guard row >= 0, column > 0, let index = dataColumn(of: tableView.tableColumns[column]) else { return }
        document.setCell(row: row + headerOffset, column: index, to: field.stringValue)
    }
}
