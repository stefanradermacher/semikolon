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
import UniformTypeIdentifiers

/// A delimited text file as a table of strings. Everything is text; the file keeps its encoding,
/// delimiter, line ending and final line break when it is saved.
final class CSVDocument: NSDocument {
    private(set) var rows: [[String]] = Array(repeating: Array(repeating: "", count: 5), count: 10)
    private(set) var columnCount = 5
    private(set) var delimiter = CSV.comma
    private var lineEnding = "\n"
    private var encoding = String.Encoding.utf8
    private var hasByteOrderMark = false
    private var endsWithNewline = true

    /// Whether the first record is shown as the column titles. A matter of display, not of the file:
    /// it is not an edit, and the app remembers it per file path.
    private(set) var hasHeaderRow = false
    private static let headerFilesKey = "HeaderRowFiles"

    func setHeaderRow(_ on: Bool) {
        hasHeaderRow = on
        guard let path = fileURL?.path else { return }
        var files = Set(UserDefaults.standard.stringArray(forKey: Self.headerFilesKey) ?? [])
        if on { files.insert(path) } else { files.remove(path) }
        UserDefaults.standard.set(files.sorted(), forKey: Self.headerFilesKey)
    }

    override func read(from url: URL, ofType typeName: String) throws {
        try super.read(from: url, ofType: typeName)
        hasHeaderRow = (UserDefaults.standard.stringArray(forKey: Self.headerFilesKey) ?? []).contains(url.path)
    }

    /// The file changes only with ⌘S.
    override class var autosavesInPlace: Bool { false }

    override func makeWindowControllers() {
        let controller = TableWindowController()
        addWindowController(controller)
        controller.reload()
    }

    // MARK: Reading and writing

    override func read(from data: Data, ofType typeName: String) throws {
        var contents = data
        var text: String?
        hasByteOrderMark = false
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]) {
            encoding = .utf16
            text = String(data: data, encoding: .utf16)
        } else {
            if data.starts(with: [0xEF, 0xBB, 0xBF]) {
                hasByteOrderMark = true
                contents = data.dropFirst(3)
            }
            if let decoded = String(data: contents, encoding: .utf8) {
                encoding = .utf8
                text = decoded
            } else if let decoded = String(data: contents, encoding: .windowsCP1252) {
                encoding = .windowsCP1252
                text = decoded
            } else {
                encoding = .isoLatin1
                text = String(data: contents, encoding: .isoLatin1)
            }
        }
        guard let text else { throw CocoaError(.fileReadInapplicableStringEncoding) }

        let bytes = Array(text.utf8)
        let isTabSeparated = UTType(typeName)?.conforms(to: .tabSeparatedText) == true
        delimiter = isTabSeparated && bytes.contains(CSV.tab) ? CSV.tab : CSV.detectDelimiter(bytes)
        lineEnding = CSV.detectLineEnding(bytes)
        endsWithNewline = bytes.last == UInt8(ascii: "\n") || bytes.last == UInt8(ascii: "\r")
        rows = CSV.parse(bytes, delimiter: delimiter)
        if rows.isEmpty { rows = [[""]] }
        columnCount = rows.map(\.count).max() ?? 1
    }

    override func data(ofType typeName: String) throws -> Data {
        if UTType(typeName)?.conforms(to: .tabSeparatedText) == true, delimiter == CSV.comma {
            delimiter = CSV.tab
        }
        let text = CSV.serialize(rows, delimiter: delimiter, lineEnding: lineEnding, endsWithNewline: endsWithNewline)
        guard var data = text.data(using: encoding) else {
            throw CocoaError(.fileWriteInapplicableStringEncoding)
        }
        if hasByteOrderMark { data = Data([0xEF, 0xBB, 0xBF]) + data }
        return data
    }

    override func revert(toContentsOf url: URL, ofType typeName: String) throws {
        try super.revert(toContentsOf: url, ofType: typeName)
        for case let controller as TableWindowController in windowControllers { controller.reload() }
    }

    // MARK: Editing

    func cell(row: Int, column: Int) -> String {
        guard row < rows.count, column < rows[row].count else { return "" }
        return rows[row][column]
    }

    func setCell(row: Int, column: Int, to value: String) {
        let old = cell(row: row, column: column)
        guard old != value else { return }
        let oldRowLength = rows[row].count
        if column >= oldRowLength {
            rows[row] += Array(repeating: "", count: column + 1 - oldRowLength)
        }
        rows[row][column] = value
        undoManager?.registerUndo(withTarget: self) { document in
            document.setCell(row: row, column: column, to: old)
            // A row that was padded for this cell returns to its length.
            if column >= oldRowLength { document.rows[row].removeLast(document.rows[row].count - oldRowLength) }
        }
        undoManager?.setActionName(String(localized: "Zelle ändern"))
        for case let controller as TableWindowController in windowControllers { controller.refresh(row: row, column: column) }
    }

    // MARK: Rows and columns

    /// What to select in the table after a structural change; indexes are data indexes.
    enum Selection {
        case rows(IndexSet)
        case columns(IndexSet)
    }

    /// Replaces the whole table; one undo step restores the previous one.
    private func apply(_ newRows: [[String]], actionName: String, select: Selection? = nil) {
        let oldRows = rows
        rows = newRows
        columnCount = max(1, rows.map(\.count).max() ?? 1)
        undoManager?.registerUndo(withTarget: self) { $0.apply(oldRows, actionName: actionName) }
        undoManager?.setActionName(actionName)
        for case let controller as TableWindowController in windowControllers {
            controller.structureChanged(select: select)
        }
    }

    func insertRows(at index: Int, count: Int) {
        guard count > 0 else { return }
        let index = min(max(index, 0), rows.count)
        var new = rows
        let blank = Array(repeating: "", count: columnCount)
        new.insert(contentsOf: Array(repeating: blank, count: count), at: index)
        apply(new, actionName: String(localized: "Zeilen einfügen"), select: .rows(IndexSet(integersIn: index..<index + count)))
    }

    func deleteRows(_ indexes: IndexSet) {
        guard !indexes.isEmpty else { return }
        var new = rows
        for index in indexes.reversed() where index < new.count { new.remove(at: index) }
        if new.isEmpty { new = [Array(repeating: "", count: columnCount)] }
        apply(new, actionName: String(localized: "Zeilen löschen"))
    }

    func insertColumns(at index: Int, count: Int) {
        guard count > 0 else { return }
        let index = min(max(index, 0), columnCount)
        var new = rows
        let blank = Array(repeating: "", count: count)
        // A record shorter than the new column has nothing after it to move.
        for row in new.indices where index <= new[row].count { new[row].insert(contentsOf: blank, at: index) }
        apply(new, actionName: String(localized: "Spalten einfügen"), select: .columns(IndexSet(integersIn: index..<index + count)))
    }

    func deleteColumns(_ indexes: IndexSet) {
        guard !indexes.isEmpty else { return }
        var new = rows
        for row in new.indices {
            for index in indexes.reversed() where index < new[row].count { new[row].remove(at: index) }
        }
        if new.allSatisfy(\.isEmpty) { new = new.map { _ in [""] } }
        apply(new, actionName: String(localized: "Spalten löschen"))
    }

    /// A short name for the status line, e.g. „Semikolon“.
    var delimiterName: String {
        switch delimiter {
        case CSV.semicolon: String(localized: "Semikolon")
        case CSV.tab: String(localized: "Tabulator")
        case CSV.pipe: String(localized: "senkrechter Strich")
        default: String(localized: "Komma")
        }
    }
}
