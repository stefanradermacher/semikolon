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
final class TableWindowController: NSWindowController, NSTableViewDataSource, NSTableViewDelegate, NSTextFieldDelegate {
    private let tableView = NSTableView()
    private let font = NSFont.systemFont(ofSize: 13)
    private static let rowNumberID = NSUserInterfaceItemIdentifier("row")
    private static let cellID = NSUserInterfaceItemIdentifier("cell")

    private var csvDocument: CSVDocument? { document as? CSVDocument }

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

        let sampleRows = document.rows.prefix(200)
        for index in 0..<document.columnCount {
            let column = NSTableColumn(identifier: NSUserInterfaceItemIdentifier("c\(index)"))
            column.title = CSV.columnName(index)
            column.minWidth = 40
            let widest = sampleRows.map { index < $0.count ? $0[index] : "" }
                .map { ($0 as NSString).size(withAttributes: [.font: font]).width }.max() ?? 0
            column.width = min(max(widest + 20, 64), 320)
            tableView.addTableColumn(column)
        }
        tableView.reloadData()
        updateSubtitle()
    }

    func refresh(row: Int, column: Int) {
        tableView.reloadData(forRowIndexes: IndexSet(integer: row), columnIndexes: IndexSet(integer: column + 1))
    }

    private func updateSubtitle() {
        guard let document = csvDocument, let window else { return }
        let rows = document.rows.count, columns = document.columnCount
        window.subtitle = String(localized: "\(rows) Zeilen × \(columns) Spalten · \(document.delimiterName)")
    }

    // MARK: Table data

    func numberOfRows(in tableView: NSTableView) -> Int { csvDocument?.rows.count ?? 0 }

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
            cell.textField?.stringValue = document.cell(row: row, column: index)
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
        document.setCell(row: row, column: index, to: field.stringValue)
    }
}
