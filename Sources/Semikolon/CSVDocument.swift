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
    private(set) var rows: [[String]] = [[""]]
    private(set) var columnCount = 1
    private(set) var delimiter = CSV.comma
    private var lineEnding = "\n"
    private var encoding = String.Encoding.utf8
    private var hasByteOrderMark = false
    private var endsWithNewline = true

    /// Whether the first record is shown as a frozen header row. A matter of display, not of the file:
    /// it is not an edit, and the app remembers per file path where it was switched off.
    private(set) var hasHeaderRow = true
    private static let noHeaderFilesKey = "NoHeaderRowFiles"

    func setHeaderRow(_ on: Bool) {
        hasHeaderRow = on
        guard let path = fileURL?.path else { return }
        var files = Set(UserDefaults.standard.stringArray(forKey: Self.noHeaderFilesKey) ?? [])
        if on { files.remove(path) } else { files.insert(path) }
        UserDefaults.standard.set(files.sorted(), forKey: Self.noHeaderFilesKey)
    }

    override func read(from url: URL, ofType typeName: String) throws {
        try super.read(from: url, ofType: typeName)
        hasHeaderRow = !(UserDefaults.standard.stringArray(forKey: Self.noHeaderFilesKey) ?? []).contains(url.path)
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
        return try encoded(rows, delimiter: delimiter)
    }

    /// Only these records and columns, written like the document itself.
    func data(records: [Int], columns: [Int], tabSeparated: Bool) throws -> Data {
        let part = records.filter { $0 < rows.count }.map { record in columns.map { cell(row: record, column: $0) } }
        return try encoded(part, delimiter: tabSeparated ? CSV.tab : delimiter)
    }

    private func encoded(_ table: [[String]], delimiter: UInt8) throws -> Data {
        let text = CSV.serialize(table, delimiter: delimiter, lineEnding: lineEnding, endsWithNewline: endsWithNewline)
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

    /// Writes a cell; one beyond the data makes the table grow to it.
    func setCell(row: Int, column: Int, to value: String) {
        guard cell(row: row, column: column) != value else { return }
        let name = String(localized: "Zelle ändern")
        if row >= rows.count || column >= columnCount {
            var new = rows
            let width = max(columnCount, column + 1)
            if column >= columnCount {
                for index in new.indices where new[index].count < width {
                    new[index] += Array(repeating: "", count: width - new[index].count)
                }
            }
            while new.count <= row { new.append(Array(repeating: "", count: width)) }
            if new[row].count <= column { new[row] += Array(repeating: "", count: column + 1 - new[row].count) }
            new[row][column] = value
            let added = column >= columnCount ? IndexChange.inserted(IndexSet(integersIn: columnCount..<width)) : .none
            apply(new, actionName: name, columns: added)
        } else {
            var record = rows[row]
            if record.count <= column { record += Array(repeating: "", count: column + 1 - record.count) }
            record[column] = value
            replace(row: row, with: record, actionName: name)
        }
    }

    private func replace(row: Int, with record: [String], actionName: String) {
        let old = rows[row]
        rows[row] = record
        undoManager?.registerUndo(withTarget: self) { $0.replace(row: row, with: old, actionName: actionName) }
        undoManager?.setActionName(actionName)
        for case let controller as TableWindowController in windowControllers { controller.cellChanged() }
    }

    /// Empties the cells where the records and columns cross, as one undo step.
    func clear(records: IndexSet, columns: IndexSet) {
        var new = rows
        for row in records where row < new.count {
            for column in columns where column < new[row].count { new[row][column] = "" }
        }
        guard new != rows else { return }
        apply(new, actionName: String(localized: "Inhalt löschen"))
    }

    /// Writes a block into these records and columns, one for each of its lines and values; a single
    /// value fills all of them. The table grows as far as needed.
    func paste(_ block: [[String]], records: [Int], columns: [Int]) {
        guard !block.isEmpty, let bottom = records.max(), let right = columns.max(), let top = records.min(),
              let left = columns.min() else { return }
        let fills = block.count == 1 && block[0].count == 1

        var new = rows
        while new.count <= bottom { new.append(Array(repeating: "", count: columnCount)) }
        for (line, row) in records.enumerated() {
            for (index, column) in columns.enumerated() {
                let values = fills ? block[0] : block[line]
                let value = fills ? values[0] : index < values.count ? values[index] : ""
                if column >= new[row].count {
                    if value.isEmpty, column < columnCount { continue }
                    new[row] += Array(repeating: "", count: column + 1 - new[row].count)
                }
                new[row][column] = value
            }
        }
        guard new != rows else { return }
        let grown = new.map(\.count).max() ?? 1
        let added = grown > columnCount ? IndexChange.inserted(IndexSet(integersIn: columnCount..<grown)) : .none
        let isBlock = bottom - top + 1 == records.count && right - left + 1 == columns.count
        apply(new, actionName: String(localized: "Einsetzen"), columns: added,
              select: isBlock ? .cells(records: top...bottom, columns: left...right) : nil)
    }

    /// Writes many cells that exist, as one undo step.
    func write(_ cells: [(record: Int, column: Int, value: String)], actionName: String) {
        var new = rows
        for cell in cells where cell.record < new.count && cell.column < new[cell.record].count {
            new[cell.record][cell.column] = cell.value
        }
        guard new != rows else { return }
        apply(new, actionName: actionName)
    }

    // MARK: Rows and columns

    /// What to select in the table after a structural change; indexes are data indexes.
    enum Selection {
        case rows(IndexSet)
        case columns(IndexSet)
        case cells(records: ClosedRange<Int>, columns: ClosedRange<Int>)
    }

    /// What a change did to the columns or records, so that widths, filter and the like follow.
    enum IndexChange {
        case none
        /// `removed` are indexes before the change, `inserted` indexes after it.
        case replaced(removed: IndexSet, inserted: IndexSet)
        /// Item `i` afterwards is item `order[i]` from before.
        case reordered([Int])

        static func inserted(_ indexes: IndexSet) -> IndexChange { .replaced(removed: [], inserted: indexes) }
        static func removed(_ indexes: IndexSet) -> IndexChange { .replaced(removed: indexes, inserted: []) }

        var reversed: IndexChange {
            switch self {
            case .none:
                return .none
            case .replaced(let removed, let inserted):
                return .replaced(removed: inserted, inserted: removed)
            case .reordered(let order):
                var back = order
                for (now, before) in order.enumerated() { back[before] = now }
                return .reordered(back)
            }
        }

        /// Where the item at `index` is afterwards; nil if it was taken away.
        func position(of index: Int) -> Int? {
            switch self {
            case .none:
                return index
            case .replaced(let removed, let inserted):
                guard !removed.contains(index) else { return nil }
                var position = index - removed.count(in: 0..<index)
                for added in inserted where added <= position { position += 1 }
                return position
            case .reordered(let order):
                return order.firstIndex(of: index)
            }
        }

        /// The same items as before among `set`; with `addingNew`, also those that came.
        func apply(to set: IndexSet, addingNew: Bool) -> IndexSet {
            switch self {
            case .none:
                return set
            case .replaced(let removed, let inserted):
                var result = set
                for range in removed.rangeView.reversed() {
                    result.remove(integersIn: range)
                    result.shift(startingAt: range.upperBound, by: -range.count)
                }
                for index in inserted {
                    result.shift(startingAt: index, by: 1)
                    if addingNew { result.insert(index) }
                }
                return result
            case .reordered(let order):
                return IndexSet(order.indices.filter { set.contains(order[$0]) })
            }
        }
    }

    /// Replaces the whole table; one undo step restores the previous one.
    private func apply(_ newRows: [[String]], actionName: String, columns: IndexChange = .none, records: IndexChange = .none,
                       select: Selection? = nil) {
        let oldRows = rows
        // Records that came or went at the end need not be named.
        var records = records
        if case .none = records, newRows.count != oldRows.count {
            records = newRows.count > oldRows.count ? .inserted(IndexSet(integersIn: oldRows.count..<newRows.count))
                : .removed(IndexSet(integersIn: newRows.count..<oldRows.count))
        }
        rows = newRows
        columnCount = max(1, rows.map(\.count).max() ?? 1)
        undoManager?.registerUndo(withTarget: self) { $0.apply(oldRows, actionName: actionName, columns: columns.reversed, records: records.reversed) }
        undoManager?.setActionName(actionName)
        for case let controller as TableWindowController in windowControllers {
            controller.structureChanged(columns: columns, records: records, select: select)
        }
    }

    func insertRows(at index: Int, count: Int) {
        guard count > 0 else { return }
        let index = min(max(index, 0), rows.count)
        var new = rows
        let blank = Array(repeating: "", count: columnCount)
        new.insert(contentsOf: Array(repeating: blank, count: count), at: index)
        apply(new, actionName: String(localized: "Zeilen einfügen"), records: .inserted(IndexSet(integersIn: index..<index + count)),
              select: .rows(IndexSet(integersIn: index..<index + count)))
    }

    func deleteRows(_ indexes: IndexSet) {
        guard !indexes.isEmpty else { return }
        var new = rows
        for index in indexes.reversed() where index < new.count { new.remove(at: index) }
        if new.isEmpty { new = [Array(repeating: "", count: columnCount)] }
        apply(new, actionName: String(localized: "Zeilen löschen"), records: .removed(indexes))
    }

    func insertColumns(at index: Int, count: Int) {
        guard count > 0 else { return }
        let index = min(max(index, 0), columnCount)
        var new = rows
        let blank = Array(repeating: "", count: count)
        // A record shorter than the new column has nothing after it to move.
        for row in new.indices where index <= new[row].count { new[row].insert(contentsOf: blank, at: index) }
        let added = IndexSet(integersIn: index..<index + count)
        apply(new, actionName: String(localized: "Spalten einfügen"), columns: .inserted(added), select: .columns(added))
    }

    func deleteColumns(_ indexes: IndexSet) {
        guard !indexes.isEmpty else { return }
        var new = rows
        for row in new.indices {
            for index in indexes.reversed() where index < new[row].count { new[row].remove(at: index) }
        }
        if new.allSatisfy(\.isEmpty) { new = new.map { _ in [""] } }
        apply(new, actionName: String(localized: "Spalten löschen"), columns: .removed(indexes))
    }

    // MARK: Moving and duplicating

    /// The order of `count` items after `moving` have been taken out and put down before the item
    /// that was at `destination`.
    private func order(of count: Int, moving: IndexSet, to destination: Int) -> [Int] {
        var order = (0..<count).filter { !moving.contains($0) }
        let position = destination - moving.count(in: 0..<destination)
        order.insert(contentsOf: moving, at: position)
        return order
    }

    /// Rearranges the fields of every record. Records may be shorter than the table; they only grow
    /// by what is needed.
    private func rearranged(_ order: [Int], added: Int) -> [[String]] {
        rows.map { record in
            let full = record + Array(repeating: "", count: max(0, columnCount - record.count))
            var new = order.map { full[$0] }
            while new.count > record.count + added, new.last?.isEmpty == true { new.removeLast() }
            return new
        }
    }

    /// Puts the rows down before record `destination`, as one block.
    func moveRows(_ indexes: IndexSet, to destination: Int) {
        guard !indexes.isEmpty else { return }
        let order = order(of: rows.count, moving: indexes, to: destination)
        guard order != Array(rows.indices) else { return }
        let start = destination - indexes.count(in: 0..<destination)
        apply(order.map { rows[$0] }, actionName: String(localized: "Zeilen verschieben"), records: .reordered(order),
              select: .rows(IndexSet(integersIn: start..<start + indexes.count)))
    }

    func moveColumns(_ indexes: IndexSet, to destination: Int) {
        guard !indexes.isEmpty else { return }
        let order = order(of: columnCount, moving: indexes, to: destination)
        guard order != Array(0..<columnCount) else { return }
        let start = destination - indexes.count(in: 0..<destination)
        apply(rearranged(order, added: 0), actionName: String(localized: "Spalten verschieben"), columns: .reordered(order),
              select: .columns(IndexSet(integersIn: start..<start + indexes.count)))
    }

    /// Copies of the rows, right after the last of them.
    func duplicateRows(_ indexes: IndexSet) {
        guard let last = indexes.last else { return }
        var new = rows
        new.insert(contentsOf: indexes.map { rows[$0] }, at: last + 1)
        apply(new, actionName: String(localized: "Zeilen duplizieren"),
              records: .inserted(IndexSet(integersIn: last + 1..<last + 1 + indexes.count)),
              select: .rows(IndexSet(integersIn: last + 1..<last + 1 + indexes.count)))
    }

    func duplicateColumns(_ indexes: IndexSet) {
        guard let last = indexes.last else { return }
        var order = Array(0..<columnCount)
        order.insert(contentsOf: indexes, at: last + 1)
        let copies = IndexSet(integersIn: last + 1..<last + 1 + indexes.count)
        apply(rearranged(order, added: indexes.count), actionName: String(localized: "Spalten duplizieren"),
              columns: .inserted(copies), select: .columns(copies))
    }

    // MARK: Sorting

    /// Rearranges the records below the header by the values of one column.
    func sort(by column: Int, ascending: Bool) {
        let first = hasHeaderRow ? 1 : 0
        guard rows.count > first + 1, column < columnCount else { return }
        let values = rows[first...].map { column < $0.count ? $0[column] : "" }
        let order = CellValue.order(of: values, ascending: ascending)
        guard order != Array(values.indices) else { return }
        apply(Array(rows[..<first]) + order.map { rows[first + $0] }, actionName: String(localized: "Sortieren"),
              records: .reordered(Array(0..<first) + order.map { first + $0 }))
    }

    // MARK: Splitting and joining columns

    static func split(_ value: String, by separator: String) -> [String] {
        value.components(separatedBy: separator)
    }

    /// The values of several cells in one; empty ones leave no doubled separators behind.
    static func join(_ values: [String], with separator: String) -> String {
        values.filter { !$0.isEmpty }.joined(separator: separator)
    }

    /// Puts the parts of every value into columns of their own, as many as the longest value needs.
    /// The header is not split; the new columns are numbered after it.
    func splitColumn(_ column: Int, by separator: String) {
        guard !separator.isEmpty, column < columnCount else { return }
        let first = hasHeaderRow ? 1 : 0
        let width = rows.dropFirst(first).reduce(1) { width, record in
            column < record.count ? max(width, Self.split(record[column], by: separator).count) : width
        }
        guard width > 1 else { return }
        let new = rows.enumerated().map { index, record -> [String] in
            guard column < record.count else { return record }
            var parts: [String]
            if index < first {
                parts = (1...width).map { record[column].isEmpty ? "" : "\(record[column]) \($0)" }
            } else {
                parts = Self.split(record[column], by: separator)
                parts += Array(repeating: "", count: width - parts.count)
            }
            var result = record
            result.replaceSubrange(column...column, with: parts)
            return result
        }
        let added = IndexSet(integersIn: column..<column + width)
        apply(new, actionName: String(localized: "Spalte teilen"),
              columns: .replaced(removed: [column], inserted: added), select: .columns(added))
    }

    /// Joins the columns into the first of them.
    func joinColumns(_ indexes: IndexSet, with separator: String) {
        guard indexes.count > 1, let target = indexes.first else { return }
        let new = rows.map { record -> [String] in
            guard target < record.count else {
                // A short record grows only if it has something to join, which it cannot have here.
                return record
            }
            var result = record
            result[target] = Self.join(indexes.compactMap { $0 < record.count ? record[$0] : nil }, with: separator)
            for index in indexes.reversed() where index != target && index < result.count { result.remove(at: index) }
            return result
        }
        apply(new, actionName: String(localized: "Spalten verbinden"),
              columns: .replaced(removed: indexes, inserted: [target]), select: .columns([target]))
    }

    // MARK: Editing in progress

    /// A cell that is still being edited counts as part of the document when it is saved or closed.
    private func commitEditing() {
        for case let controller as TableWindowController in windowControllers { controller.commitEditing() }
    }

    override func save(to url: URL, ofType typeName: String, for operation: NSDocument.SaveOperationType,
                       completionHandler: @escaping (Error?) -> Void) {
        commitEditing()
        super.save(to: url, ofType: typeName, for: operation, completionHandler: completionHandler)
    }

    override func canClose(withDelegate delegate: Any, shouldClose shouldCloseSelector: Selector?,
                           contextInfo: UnsafeMutableRawPointer?) {
        commitEditing()
        super.canClose(withDelegate: delegate, shouldClose: shouldCloseSelector, contextInfo: contextInfo)
    }

    /// The delimiter of the text that goes to the pasteboard, as chosen in the settings.
    var copyDelimiter: UInt8 { CopyDelimiter.preferred.byte(document: delimiter) }

    var encodingName: String {
        switch encoding {
        case .utf8: hasByteOrderMark ? "UTF-8 BOM" : "UTF-8"
        case .utf16: "UTF-16"
        case .windowsCP1252: "Windows-1252"
        default: "ISO Latin 1"
        }
    }

    var lineEndingName: String {
        switch lineEnding {
        case "\r\n": "CRLF"
        case "\r": "CR"
        default: "LF"
        }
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
