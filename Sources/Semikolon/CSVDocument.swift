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
    private var spelling = Spelling()
    private var separatorLine: SeparatorLine?
    private var isBigEndian = false

    /// What differs from the file as it was opened or saved.
    private(set) var changes = Changes()
    private(set) var summary = Changes.Summary()
    /// Counts every change of the table, so that a copy made of it can tell that it is out of date.
    private(set) var revision = 0
    private var summaryWork: DispatchWorkItem?

    /// Whether the first record is shown as a frozen header row. A matter of display, not of the file:
    /// it is not an edit, and the app remembers per file path where it was switched off.
    private(set) var hasHeaderRow = true
    private static let noHeaderFilesKey = "NoHeaderRowFiles"

    /// Whether the table is locked against changes: a matter of display, remembered per file path like the
    /// header row. Reading, searching, filtering and saving a copy stay possible.
    private(set) var isReadOnly = false
    private static let readOnlyFilesKey = "ReadOnlyFiles"

    func setReadOnly(_ on: Bool) {
        isReadOnly = on
        guard let path = fileURL?.path else { return }
        var files = Set(UserDefaults.standard.stringArray(forKey: Self.readOnlyFilesKey) ?? [])
        if on { files.insert(path) } else { files.remove(path) }
        UserDefaults.standard.set(files.sorted(), forKey: Self.readOnlyFilesKey)
    }

    /// False, with a beep, while the table is locked.
    var allowsEditing: Bool {
        if isReadOnly { NSSound.beep() }
        return !isReadOnly
    }

    func setHeaderRow(_ on: Bool) {
        hasHeaderRow = on
        guard let path = fileURL?.path else { return }
        var files = Set(UserDefaults.standard.stringArray(forKey: Self.noHeaderFilesKey) ?? [])
        if on { files.remove(path) } else { files.insert(path) }
        UserDefaults.standard.set(files.sorted(), forKey: Self.noHeaderFilesKey)
    }

    /// Above this size a file takes long enough to read that the app says so.
    private static let largeFile = 20_000_000
    private var progress: ProgressPanel?

    /// Files are read off the main thread, so that the app stays usable meanwhile.
    override class func canConcurrentlyReadDocuments(ofType typeName: String) -> Bool { true }

    /// Delimiter and encoding as chosen for this file; what is nil is found out from the text.
    private var chosen = FileFormat()
    private var formatChanged = false
    private var fileExtension = ""
    /// What was wrong with the file when it was read.
    private(set) var issues: [FileIssue] = []

    /// Reads the file again with another delimiter or encoding, and keeps the choice for it.
    func reread(with change: (inout FileFormat) -> Void) throws {
        guard let url = fileURL, let type = fileType else { return }
        var format = FileMemory.format(of: url) ?? FileFormat()
        change(&format)
        FileMemory.remember(format, of: url)
        try revert(toContentsOf: url, ofType: type)
    }

    /// Changes how the file will be written. An edit like any other: it can be undone.
    func setSaveFormat(delimiter: UInt8? = nil, encoding: String.Encoding? = nil, byteOrderMark: Bool? = nil,
                       lineEnding: String? = nil) {
        formatChanged = true
        let old = (self.delimiter, self.encoding, hasByteOrderMark, self.lineEnding)
        self.delimiter = delimiter ?? self.delimiter
        self.encoding = encoding ?? self.encoding
        hasByteOrderMark = byteOrderMark ?? hasByteOrderMark
        if encoding != nil { isBigEndian = false }
        self.lineEnding = lineEnding ?? self.lineEnding
        undoManager?.registerUndo(withTarget: self) {
            $0.setSaveFormat(delimiter: old.0, encoding: old.1, byteOrderMark: old.2, lineEnding: old.3)
        }
        undoManager?.setActionName(String(localized: "Dateiformat ändern"))
        for case let controller as TableWindowController in windowControllers { controller.cellChanged() }
    }

    var format: (delimiter: UInt8, encoding: String.Encoding, byteOrderMark: Bool, lineEnding: String) {
        (delimiter, encoding, hasByteOrderMark, lineEnding)
    }

    override func read(from url: URL, ofType typeName: String) throws {
        chosen = FileMemory.format(of: url) ?? FileFormat()
        fileExtension = url.pathExtension.lowercased()
        let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize) ?? 0
        if size > Self.largeFile, !Thread.isMainThread {
            let name = url.lastPathComponent
            DispatchQueue.main.sync {
                progress = ProgressPanel(String(localized: "„\(name)“ wird geöffnet …"))
                progress?.orderFront()
            }
        }
        do {
            try super.read(from: url, ofType: typeName)
        } catch {
            DispatchQueue.main.async { [self] in closeProgress() }
            throw error
        }
        hasHeaderRow = !(UserDefaults.standard.stringArray(forKey: Self.noHeaderFilesKey) ?? []).contains(url.path)
        isReadOnly = (UserDefaults.standard.stringArray(forKey: Self.readOnlyFilesKey) ?? []).contains(url.path)
    }

    private func closeProgress() {
        progress?.close()
        progress = nil
    }

    /// The file changes only with ⌘S.
    override class var autosavesInPlace: Bool { false }

    override func makeWindowControllers() {
        let controller = TableWindowController()
        addWindowController(controller)
        controller.reload()
        closeProgress()
    }

    // MARK: Reading and writing

    override func read(from data: Data, ofType typeName: String) throws {
        guard let decoded = FileFormat.decode(data, as: chosen.encoding.map(String.Encoding.init(rawValue:))) else {
            throw CocoaError(.fileReadInapplicableStringEncoding)
        }
        let text = decoded.text
        encoding = decoded.encoding
        hasByteOrderMark = decoded.byteOrderMark

        isBigEndian = encoding == .utf16 && data.starts(with: [0xFE, 0xFF])

        var bytes = Array(text.utf8)
        // Excel's line naming the separator is not a row of the table.
        separatorLine = SeparatorLine(bytes)
        bytes.removeFirst(separatorLine?.length ?? 0)
        let isTabSeparated = UTType(typeName)?.conforms(to: .tabSeparatedText) == true
        // Where the name of the file says what separates, that counts, if the text bears it out.
        let named = isTabSeparated || fileExtension == "tab" ? CSV.tab : fileExtension == "psv" ? CSV.pipe : nil
        delimiter = chosen.delimiter ?? separatorLine?.delimiter ?? named.flatMap { bytes.contains($0) ? $0 : nil } ?? CSV.detectDelimiter(bytes)
        lineEnding = CSV.detectLineEnding(bytes)
        endsWithNewline = bytes.last == UInt8(ascii: "\n") || bytes.last == UInt8(ascii: "\r")
        let panel = progress
        let notes = ParseNotes()
        rows = CSV.parse(bytes, delimiter: delimiter, notes: notes, progress: panel.map { panel in
            { share in DispatchQueue.main.async { panel.show(share) } }
        })
        // U+FFFD in UTF-8.
        let replacements = bytes.indices.dropLast(2).contains { bytes[$0] == 0xEF && bytes[$0 + 1] == 0xBF && bytes[$0 + 2] == 0xBD }
        issues = FileIssue.find(in: rows, parsed: notes, replacements: replacements)
        // What is inside an open quote belongs to it, the last line ending too.
        if notes.unclosedQuote.count > 0 { endsWithNewline = false }
        spelling = Spelling(bytes: bytes, rows: rows, notes: notes, delimiter: delimiter, lineEnding: lineEnding)
        if rows.isEmpty { rows = [[""]] }
        columnCount = rows.map(\.count).max() ?? 1
        changes = Changes(rows: rows, columnCount: columnCount)
        summary = Changes.Summary()
        revision += 1
    }

    /// Saving does not hold up the window: the table is taken as it is, and written from the side.
    override func canAsynchronouslyWrite(to url: URL, ofType typeName: String,
                                         for saveOperation: NSDocument.SaveOperationType) -> Bool { true }

    override func data(ofType typeName: String) throws -> Data {
        if UTType(typeName)?.conforms(to: .tabSeparatedText) == true, delimiter == CSV.comma, typeName != fileType {
            delimiter = CSV.tab
        }
        let table = rows, delimiter = delimiter, spelling = spelling
        // From here on the table may be edited again; `table` keeps what is being saved.
        unblockUserInteraction()
        return try encoded(table, delimiter: delimiter, spelling: spelling)
    }

    /// Only these records and columns, written like the document itself.
    func data(records: [Int], columns: [Int], tabSeparated: Bool) throws -> Data {
        let part = records.filter { $0 < rows.count }.map { record in columns.map { cell(row: record, column: $0) } }
        return try encoded(part, delimiter: tabSeparated ? CSV.tab : delimiter, spelling: spelling.picking(columns))
    }

    private func encoded(_ table: [[String]], delimiter: UInt8, spelling: Spelling) throws -> Data {
        var text = CSV.serialize(table, delimiter: delimiter, lineEnding: lineEnding, endsWithNewline: endsWithNewline,
                                 spelling: spelling)
        if let separatorLine {
            // It names what now separates; where nothing was changed, it stays as it was.
            let named = delimiter == spelling.delimiter ? separatorLine.delimiter : delimiter
            let end = separatorLine.end.isEmpty && !text.isEmpty ? lineEnding : separatorLine.end
            text = "sep=" + String(UnicodeScalar(named)) + end + text
        }
        let bigEndian = encoding == .utf16 && isBigEndian
        guard var data = text.data(using: bigEndian ? .utf16BigEndian : encoding) else {
            throw CocoaError(.fileWriteInapplicableStringEncoding)
        }
        if bigEndian { data = Data([0xFE, 0xFF]) + data }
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
        guard allowsEditing else { return }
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
        noteChange()
        undoManager?.registerUndo(withTarget: self) { $0.replace(row: row, with: old, actionName: actionName) }
        undoManager?.setActionName(actionName)
        for case let controller as TableWindowController in windowControllers { controller.cellChanged() }
    }

    /// Empties the cells where the records and columns cross, as one undo step.
    func clear(records: IndexSet, columns: IndexSet) {
        guard allowsEditing else { return }
        var new = rows
        for row in records where row < new.count {
            for column in columns where column < new[row].count { new[row][column] = "" }
        }
        guard new != rows else { return }
        apply(new, actionName: String(localized: "Inhalt löschen"))
    }

    /// Writes a block into these records and columns, one for each of its lines and values; a single
    /// value fills all of them. The table grows as far as needed.
    func paste(_ block: [[String]], records: [Int], columns: [Int], actionName: String = String(localized: "Einsetzen")) {
        guard allowsEditing else { return }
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
        apply(new, actionName: actionName, columns: added,
              select: isBlock ? .cells(records: top...bottom, columns: left...right) : nil)
    }

    /// Replaces the whole table, which may come out with other rows and columns; one undo step.
    func replaceTable(_ block: [[String]], actionName: String) {
        guard allowsEditing else { return }
        guard !block.isEmpty, block != rows else { return }
        let width = max(1, block.map(\.count).max() ?? 1)
        let columns: IndexChange = width > columnCount ? .inserted(IndexSet(integersIn: columnCount..<width))
            : width < columnCount ? .removed(IndexSet(integersIn: width..<columnCount)) : .none
        apply(block, actionName: actionName, columns: columns)
    }

    /// Writes many cells that exist, as one undo step.
    func write(_ cells: [(record: Int, column: Int, value: String)], actionName: String) {
        guard allowsEditing else { return }
        var new = rows
        for cell in cells where cell.record < new.count && cell.column < new[cell.record].count {
            new[cell.record][cell.column] = cell.value
        }
        guard new != rows else { return }
        apply(new, actionName: actionName)
    }

    // MARK: Changes against the original

    /// Something changed in the table: the summary is worked out again once it is quiet.
    private func noteChange() {
        revision += 1
        let current = revision
        summaryWork?.cancel()
        let work = DispatchWorkItem { [weak self] in
            guard let self else { return }
            let changes = self.changes, rows = self.rows
            DispatchQueue.global(qos: .userInitiated).async {
                let result = changes.summary(of: rows)
                DispatchQueue.main.async { [weak self] in
                    guard let self, self.revision == current else { return }
                    self.summary = result
                    for case let controller as TableWindowController in self.windowControllers { controller.changesSummarized() }
                }
            }
        }
        summaryWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.2, execute: work)
    }

    /// How a cell differs from the file; nil if it does not.
    func change(row: Int, column: Int) -> Changes.Kind? {
        changes.kind(row: row, column: column, value: cell(row: row, column: column))
    }

    /// The line under the window title: that the table was edited, and how.
    var changeDescription: String {
        // A table that has no file yet, like the answer to a question, is not one that was edited.
        guard isDocumentEdited, fileURL != nil || !summary.isEmpty else { return "" }
        var parts: [String] = []
        let s = summary
        if s.edited > 0 { parts.append(s.edited == 1 ? String(localized: "1 Zelle geändert") : String(localized: "\(s.edited) Zellen geändert")) }
        if s.newRows > 0 { parts.append(s.newRows == 1 ? String(localized: "1 Zeile neu") : String(localized: "\(s.newRows) Zeilen neu")) }
        if s.newColumns > 0 { parts.append(s.newColumns == 1 ? String(localized: "1 Spalte neu") : String(localized: "\(s.newColumns) Spalten neu")) }
        if s.deletedRows > 0 { parts.append(s.deletedRows == 1 ? String(localized: "1 Zeile gelöscht") : String(localized: "\(s.deletedRows) Zeilen gelöscht")) }
        if s.deletedColumns > 0 { parts.append(s.deletedColumns == 1 ? String(localized: "1 Spalte gelöscht") : String(localized: "\(s.deletedColumns) Spalten gelöscht")) }
        return ([String(localized: "Bearbeitet")] + parts).joined(separator: " · ")
    }

    override func updateChangeCount(_ change: NSDocument.ChangeType) {
        super.updateChangeCount(change)
        for case let controller as TableWindowController in windowControllers { controller.changesSummarized() }
    }

    /// Puts cells of these records and columns back as they were in the file.
    func restoreOriginals(records: [Int], columns: [Int]) {
        guard allowsEditing else { return }
        var cells: [(record: Int, column: Int, value: String)] = []
        for record in records {
            for column in columns {
                if case .edited(let original)? = change(row: record, column: column) { cells.append((record, column, original)) }
            }
        }
        put(cells)
    }

    func hasEdits(inRecord record: Int) -> Bool { changes.hasEdits(in: rows, record: record) }

    /// Puts every changed cell of these records back; rows that are new stay.
    func restoreOriginals(inRecords records: [Int]) {
        guard allowsEditing else { return }
        guard let first = records.min(), let last = records.max() else { return }
        let wanted = Set(records)
        put(changes.edits(in: rows, records: first..<last + 1).filter { wanted.contains($0.record) })
    }

    private func put(_ cells: [(record: Int, column: Int, value: String)]) {
        guard !cells.isEmpty else { return }
        var new = rows
        for cell in cells {
            if new[cell.record].count <= cell.column { new[cell.record] += Array(repeating: "", count: cell.column + 1 - new[cell.record].count) }
            new[cell.record][cell.column] = cell.value
        }
        apply(new, actionName: cells.count == 1 ? String(localized: "Original wiederherstellen") : String(localized: "Originale wiederherstellen"))
    }

    /// The table as it was in the file, with one undo step to get back.
    func discardAllChanges() {
        guard allowsEditing else { return }
        guard !changes.summary(of: rows).isEmpty else { return }
        let target = changes.original
        let width = max(1, target.map(\.count).max() ?? 1)
        let records: IndexChange = changes.rowsAreOriginal ? .none
            : .replaced(removed: IndexSet(integersIn: 0..<rows.count), inserted: IndexSet(integersIn: 0..<target.count))
        let columns: IndexChange = changes.columnsAreOriginal ? .none
            : .replaced(removed: IndexSet(integersIn: 0..<columnCount), inserted: IndexSet(integersIn: 0..<width))
        apply(target, actionName: String(localized: "Alle Änderungen verwerfen"), columns: columns, records: records,
              origin: Changes(rows: target, columnCount: width).origin)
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
                       select: Selection? = nil, origin: Changes.Origin? = nil) {
        let oldRows = rows
        let oldOrigin = changes.origin
        // Records that came or went at the end need not be named.
        var records = records
        if case .none = records, newRows.count != oldRows.count {
            records = newRows.count > oldRows.count ? .inserted(IndexSet(integersIn: oldRows.count..<newRows.count))
                : .removed(IndexSet(integersIn: newRows.count..<oldRows.count))
        }
        rows = newRows
        columnCount = max(1, rows.map(\.count).max() ?? 1)
        if let origin {
            changes.restore(origin)
        } else {
            changes.follow(records: records, columns: columns, rowCount: rows.count, columnCount: columnCount)
        }
        noteChange()
        undoManager?.registerUndo(withTarget: self) {
            $0.apply(oldRows, actionName: actionName, columns: columns.reversed, records: records.reversed, origin: oldOrigin)
        }
        undoManager?.setActionName(actionName)
        for case let controller as TableWindowController in windowControllers {
            controller.structureChanged(columns: columns, records: records, select: select)
        }
    }

    /// What undoing a column change needs: where each old column is afterwards, the values of those
    /// that are gone or altered, and the length of every record. A copy of the table would cost as
    /// much memory as the table itself, for every single change.
    private struct ColumnMemory {
        let positions: [Int?]
        let saved: [Int: [String]]
        let lengths: [Int32]

        func restore(_ rows: [[String]]) -> [[String]] {
            rows.indices.map { record in
                let row = rows[record]
                return (0..<Int(lengths[record])).map { column in
                    guard let position = positions[column] else { return saved[column]![record] }
                    return position < row.count ? row[position] : ""
                }
            }
        }
    }

    /// Changes the columns. `positions` names for every old column where it is found unchanged
    /// afterwards, nil if it is gone or altered; `transform` builds the new rows.
    private func changeColumns(_ actionName: String, positions: [Int?], change: IndexChange, select: Selection?,
                               transform: @escaping () -> [[String]]) {
        var saved: [Int: [String]] = [:]
        for (column, position) in positions.enumerated() where position == nil {
            saved[column] = rows.map { column < $0.count ? $0[column] : "" }
        }
        let memory = ColumnMemory(positions: positions, saved: saved, lengths: rows.map { Int32($0.count) })
        let oldOrigin = changes.origin
        show(transform(), columns: change, select: select)
        undoManager?.registerUndo(withTarget: self) { document in
            document.show(memory.restore(document.rows), columns: change.reversed, select: nil, origin: oldOrigin)
            // Redoing is doing the same again on the restored table.
            document.undoManager?.registerUndo(withTarget: document) {
                $0.changeColumns(actionName, positions: positions, change: change, select: select, transform: transform)
            }
            document.undoManager?.setActionName(actionName)
        }
        undoManager?.setActionName(actionName)
    }

    private func show(_ newRows: [[String]], columns: IndexChange, select: Selection?, origin: Changes.Origin? = nil) {
        rows = newRows
        columnCount = max(1, rows.map(\.count).max() ?? 1)
        if let origin {
            changes.restore(origin)
        } else {
            changes.follow(records: .none, columns: columns, rowCount: rows.count, columnCount: columnCount)
        }
        noteChange()
        for case let controller as TableWindowController in windowControllers {
            controller.structureChanged(columns: columns, records: .none, select: select)
        }
    }

    func insertRows(at index: Int, count: Int) {
        guard allowsEditing else { return }
        guard count > 0 else { return }
        let index = min(max(index, 0), rows.count)
        var new = rows
        let blank = Array(repeating: "", count: columnCount)
        new.insert(contentsOf: Array(repeating: blank, count: count), at: index)
        apply(new, actionName: String(localized: "Zeilen einfügen"), records: .inserted(IndexSet(integersIn: index..<index + count)),
              select: .rows(IndexSet(integersIn: index..<index + count)))
    }

    /// Puts new rows at the end of the table, as one undo step.
    func appendRows(_ added: [[String]], actionName: String) {
        guard allowsEditing else { return }
        guard !added.isEmpty else { return }
        let index = rows.count
        let width = max(columnCount, added.map(\.count).max() ?? 0)
        var new = rows
        new.append(contentsOf: added.map { $0 + Array(repeating: "", count: width - $0.count) })
        apply(new, actionName: actionName, columns: width > columnCount ? .inserted(IndexSet(integersIn: columnCount..<width)) : .none,
              records: .inserted(IndexSet(integersIn: index..<index + added.count)),
              select: .rows(IndexSet(integersIn: index..<index + added.count)))
    }

    func deleteRows(_ indexes: IndexSet, actionName: String = String(localized: "Zeilen löschen")) {
        guard allowsEditing else { return }
        guard !indexes.isEmpty else { return }
        var new = rows
        for index in indexes.reversed() where index < new.count { new.remove(at: index) }
        if new.isEmpty { new = [Array(repeating: "", count: columnCount)] }
        apply(new, actionName: actionName, records: .removed(indexes))
    }

    func insertColumns(at index: Int, count: Int) {
        guard allowsEditing else { return }
        guard count > 0 else { return }
        let index = min(max(index, 0), columnCount)
        let added = IndexSet(integersIn: index..<index + count)
        changeColumns(String(localized: "Spalten einfügen"), positions: (0..<columnCount).map { $0 < index ? $0 : $0 + count },
                      change: .inserted(added), select: .columns(added)) { [unowned self] in
            var new = rows
            let blank = Array(repeating: "", count: count)
            // A record shorter than the new column has nothing after it to move.
            for row in new.indices where index <= new[row].count { new[row].insert(contentsOf: blank, at: index) }
            return new
        }
    }

    func deleteColumns(_ indexes: IndexSet) {
        guard allowsEditing else { return }
        guard !indexes.isEmpty else { return }
        let positions = (0..<columnCount).map { indexes.contains($0) ? nil : $0 - indexes.count(in: 0..<$0) }
        changeColumns(String(localized: "Spalten löschen"), positions: positions, change: .removed(indexes), select: nil) { [unowned self] in
            var new = rows
            for row in new.indices {
                for index in indexes.reversed() where index < new[row].count { new[row].remove(at: index) }
            }
            if new.allSatisfy(\.isEmpty) { new = new.map { _ in [""] } }
            return new
        }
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
        guard allowsEditing else { return }
        guard !indexes.isEmpty else { return }
        let order = order(of: rows.count, moving: indexes, to: destination)
        guard order != Array(rows.indices) else { return }
        let start = destination - indexes.count(in: 0..<destination)
        apply(order.map { rows[$0] }, actionName: String(localized: "Zeilen verschieben"), records: .reordered(order),
              select: .rows(IndexSet(integersIn: start..<start + indexes.count)))
    }

    func moveColumns(_ indexes: IndexSet, to destination: Int) {
        guard allowsEditing else { return }
        guard !indexes.isEmpty else { return }
        let order = order(of: columnCount, moving: indexes, to: destination)
        guard order != Array(0..<columnCount) else { return }
        let start = destination - indexes.count(in: 0..<destination)
        changeColumns(String(localized: "Spalten verschieben"), positions: (0..<columnCount).map { order.firstIndex(of: $0) },
                      change: .reordered(order), select: .columns(IndexSet(integersIn: start..<start + indexes.count))) { [unowned self] in
            rearranged(order, added: 0)
        }
    }

    /// Copies of the rows, right after the last of them.
    func duplicateRows(_ indexes: IndexSet) {
        guard allowsEditing else { return }
        guard let last = indexes.last else { return }
        var new = rows
        new.insert(contentsOf: indexes.map { rows[$0] }, at: last + 1)
        apply(new, actionName: String(localized: "Zeilen duplizieren"),
              records: .inserted(IndexSet(integersIn: last + 1..<last + 1 + indexes.count)),
              select: .rows(IndexSet(integersIn: last + 1..<last + 1 + indexes.count)))
    }

    func duplicateColumns(_ indexes: IndexSet) {
        guard allowsEditing else { return }
        guard let last = indexes.last else { return }
        var order = Array(0..<columnCount)
        order.insert(contentsOf: indexes, at: last + 1)
        let copies = IndexSet(integersIn: last + 1..<last + 1 + indexes.count)
        changeColumns(String(localized: "Spalten duplizieren"), positions: (0..<columnCount).map { order.firstIndex(of: $0) },
                      change: .inserted(copies), select: .columns(copies)) { [unowned self] in
            rearranged(order, added: indexes.count)
        }
    }

    // MARK: Sorting

    /// Rearranges the records below the header by the values of one column.
    func sort(by column: Int, ascending: Bool) {
        guard allowsEditing else { return }
        guard let values = sortValues(of: column) else { return }
        sort(inOrder: CellValue.order(of: values, ascending: ascending))
    }

    /// What a sort goes by; nil if there is nothing to sort. The order may be worked out elsewhere.
    func sortValues(of column: Int) -> [String]? {
        let first = hasHeaderRow ? 1 : 0
        guard rows.count > first + 1, column < columnCount else { return nil }
        return rows[first...].map { column < $0.count ? $0[column] : "" }
    }

    /// Puts the records below the header into this order.
    func sort(inOrder order: [Int]) {
        guard allowsEditing else { return }
        let first = hasHeaderRow ? 1 : 0
        guard order.count == rows.count - first, order != Array(order.indices) else { return }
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
        guard allowsEditing else { return }
        guard !separator.isEmpty, column < columnCount else { return }
        let first = hasHeaderRow ? 1 : 0
        let width = rows.dropFirst(first).reduce(1) { width, record in
            column < record.count ? max(width, Self.split(record[column], by: separator).count) : width
        }
        guard width > 1 else { return }
        let added = IndexSet(integersIn: column..<column + width)
        let positions = (0..<columnCount).map { $0 == column ? nil : $0 < column ? $0 : $0 + width - 1 }
        changeColumns(String(localized: "Spalte teilen"), positions: positions,
                      change: .replaced(removed: [column], inserted: added), select: .columns(added)) { [unowned self] in
            rows.enumerated().map { index, record -> [String] in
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
        }
    }

    /// Joins the columns into the first of them.
    func joinColumns(_ indexes: IndexSet, with separator: String) {
        guard allowsEditing else { return }
        guard indexes.count > 1, let target = indexes.first else { return }
        let removed = indexes.subtracting([target])
        let positions = (0..<columnCount).map { indexes.contains($0) ? nil : $0 - removed.count(in: 0..<$0) }
        changeColumns(String(localized: "Spalten verbinden"), positions: positions,
                      change: .replaced(removed: indexes, inserted: [target]), select: .columns([target])) { [unowned self] in
            rows.map { record -> [String] in
                // A short record has nothing to join.
                guard target < record.count else { return record }
                var result = record
                result[target] = Self.join(indexes.compactMap { $0 < record.count ? record[$0] : nil }, with: separator)
                for index in removed.reversed() where index < result.count { result.remove(at: index) }
                return result
            }
        }
    }

    // MARK: Printing

    override func printOperation(withSettings settings: [NSPrintInfo.AttributeKey: Any]) throws -> NSPrintOperation {
        commitEditing()
        guard let view = windowControllers.lazy.compactMap({ ($0 as? TableWindowController)?.printView() }).first else {
            throw CocoaError(.featureUnsupported)
        }
        let info = printInfo.copy() as! NSPrintInfo
        info.dictionary().addEntries(from: settings)
        info.isHorizontallyCentered = false
        info.isVerticallyCentered = false
        for margin in [\NSPrintInfo.leftMargin, \.rightMargin, \.topMargin, \.bottomMargin] { info[keyPath: margin] = 36 }
        view.paginate(info)
        let operation = NSPrintOperation(view: view, printInfo: info)
        operation.printPanel.options.formUnion([.showsPaperSize, .showsOrientation])
        operation.printPanel.addAccessoryController(PrintOptions(view))
        return operation
    }

    // MARK: Appending files

    /// The cells of another file, read as it would be opened.
    static func cells(of url: URL) throws -> [[String]] {
        let chosen = FileMemory.format(of: url)
        let data = try Data(contentsOf: url)
        guard let decoded = FileFormat.decode(data, as: chosen?.encoding.map(String.Encoding.init(rawValue:))) else {
            throw CocoaError(.fileReadInapplicableStringEncoding)
        }
        var bytes = Array(decoded.text.utf8)
        let line = SeparatorLine(bytes)
        bytes.removeFirst(line?.length ?? 0)
        return CSV.parse(bytes, delimiter: chosen?.delimiter ?? line?.delimiter ?? CSV.detectDelimiter(bytes))
    }

    func append(_ files: [[[String]]]) {
        guard allowsEditing else { return }
        let new = SplitAndMerge.merge(rows, with: files, header: hasHeaderRow)
        guard new != rows else { return }
        let width = new.map(\.count).max() ?? 1
        apply(new, actionName: String(localized: "Dateien anhängen"),
              columns: width > columnCount ? .inserted(IndexSet(integersIn: columnCount..<width)) : .none)
    }

    // MARK: Duplicating

    /// An unsaved copy of the table as it is now, in a window of its own.
    @objc func duplicateTable(_ sender: Any?) {
        commitEditing()
        let copy = CSVDocument()
        copy.rows = rows
        copy.columnCount = columnCount
        copy.delimiter = delimiter
        copy.encoding = encoding
        copy.hasByteOrderMark = hasByteOrderMark
        copy.lineEnding = lineEnding
        copy.endsWithNewline = endsWithNewline
        copy.spelling = spelling
        copy.separatorLine = separatorLine
        copy.isBigEndian = isBigEndian
        copy.hasHeaderRow = hasHeaderRow
        copy.changes = Changes(rows: rows, columnCount: columnCount)
        copy.fileType = fileType
        let name = (displayName as NSString).deletingPathExtension
        copy.displayName = String(localized: "\(name) Kopie")
        NSDocumentController.shared.addDocument(copy)
        copy.makeWindowControllers()
        copy.showWindows()
        copy.updateChangeCount(.changeDone)
    }

    // MARK: Result of a question

    /// A table of its own for what an SQL question found; unsaved, so closing it asks.
    static func result(header: [String], rows: [[String]], title: String, like source: CSVDocument) -> CSVDocument {
        let document = CSVDocument()
        document.rows = [header] + rows
        document.columnCount = max(1, header.count)
        document.delimiter = source.delimiter
        document.encoding = .utf8
        document.lineEnding = source.lineEnding
        document.fileType = source.fileType
        document.changes = Changes(rows: document.rows, columnCount: document.columnCount)
        document.displayName = title
        return document
    }

    // MARK: Renaming

    /// What is kept about a file by its path goes along.
    override func move(to url: URL, completionHandler: ((Error?) -> Void)? = nil) {
        let old = fileURL
        for case let controller as TableWindowController in windowControllers { controller.remember() }
        let format = old.flatMap(FileMemory.format(of:))
        super.move(to: url) { [weak self] error in
            if error == nil, let self, let old, let new = self.fileURL {
                FileMemory.remember(format, of: new)
                if let view = FileMemory.view(of: old) { FileMemory.remember(view, of: new) }
                if let alias = FileMemory.alias(of: old) { FileMemory.setAlias(alias, of: new) }
                if !self.hasHeaderRow { self.setHeaderRow(false) }
            }
            completionHandler?(error)
        }
    }

    // MARK: Changes from outside

    private var pendingCheck: DispatchWorkItem?
    private var isAsking = false

    /// Coordinated writers are announced here; others are noticed when the window comes forward.
    override func presentedItemDidChange() {
        super.presentedItemDidChange()
        DispatchQueue.main.async { [weak self] in self?.checkForOutsideChanges() }
    }

    func checkForOutsideChanges() {
        // A writer may still be busy: wait for a moment of quiet.
        pendingCheck?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.reloadIfChanged() }
        pendingCheck = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    private func reloadIfChanged() {
        guard !isAsking, let url = fileURL, let type = fileType, let known = fileModificationDate,
              let date = (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date,
              abs(date.timeIntervalSince(known)) > 0.001 else { return }
        commitEditing()
        let reload = { [weak self] in
            guard let self else { return }
            do { try self.revert(toContentsOf: url, ofType: type) } catch { self.presentError(error) }
        }
        guard isDocumentEdited else { return reload() }
        guard let window = windowControllers.first?.window, window.attachedSheet == nil else { return }
        isAsking = true
        let alert = NSAlert()
        alert.messageText = String(localized: "Die Datei wurde von einem anderen Programm geändert.")
        alert.informativeText = String(localized: "Neu laden verwirft deine nicht gesicherten Änderungen.")
        alert.addButton(withTitle: String(localized: "Meine Fassung behalten"))
        alert.addButton(withTitle: String(localized: "Neu laden"))
        alert.beginSheetModal(for: window) { [weak self] response in
            self?.isAsking = false
            if response == .alertSecondButtonReturn {
                reload()
            } else {
                // Asked and answered; saving will replace what the other program wrote.
                self?.fileModificationDate = date
            }
        }
    }

    // MARK: Files of other kinds

    /// Whatever was read as a table can be written as one; else „Sichern“ stays disabled.
    override class func isNativeType(_ type: String) -> Bool { true }

    /// A `.txt` or `.psv` is saved as what it was, under its own name.
    override func writableTypes(for saveOperation: NSDocument.SaveOperationType) -> [String] {
        var types = super.writableTypes(for: saveOperation)
        if let fileType, !types.contains(fileType) { types.insert(fileType, at: 0) }
        return types
    }

    override func fileNameExtension(forType typeName: String, saveOperation: NSDocument.SaveOperationType) -> String? {
        if typeName == fileType, let own = fileURL?.pathExtension, !own.isEmpty { return own }
        return super.fileNameExtension(forType: typeName, saveOperation: saveOperation)
    }

    // MARK: Editing in progress

    /// A cell that is still being edited counts as part of the document when it is saved or closed.
    private func commitEditing() {
        for case let controller as TableWindowController in windowControllers { controller.commitEditing() }
    }

    override func save(to url: URL, ofType typeName: String, for operation: NSDocument.SaveOperationType,
                       completionHandler: @escaping (Error?) -> Void) {
        commitEditing()
        let saved = (rows: rows, columns: columnCount, revision: revision)
        super.save(to: url, ofType: typeName, for: operation) { [weak self] error in
            // The table is the new original once it is saved, if it was not edited meanwhile.
            if error == nil, let self, operation == .saveOperation || operation == .saveAsOperation, saved.revision == self.revision {
                self.changes = Changes(rows: saved.rows, columnCount: saved.columns)
                self.summary = Changes.Summary()
                for case let controller as TableWindowController in self.windowControllers {
                    controller.cellChanged()
                    controller.changesSummarized()
                }
            }
            // What was written is how the file has to be read next time.
            if error == nil, let self, self.formatChanged || FileMemory.format(of: url) != nil {
                FileMemory.remember(FileFormat(delimiter: self.delimiter, encoding: self.encoding.rawValue), of: url)
            }
            // A file saved under a new name takes its view along.
            for case let controller as TableWindowController in self?.windowControllers ?? [] { controller.remember() }
            completionHandler(error)
        }
    }

    override func canClose(withDelegate delegate: Any, shouldClose shouldCloseSelector: Selector?,
                           contextInfo: UnsafeMutableRawPointer?) {
        commitEditing()
        super.canClose(withDelegate: delegate, shouldClose: shouldCloseSelector, contextInfo: contextInfo)
    }

    /// The delimiter of the text that goes to the pasteboard, as chosen in the settings.
    var copyDelimiter: UInt8 { CopyDelimiter.preferred.byte(document: delimiter) }

    var encodingName: String {
        encoding == .utf8 && hasByteOrderMark ? "UTF-8 BOM" : FileFormat.name(of: encoding)
    }

    var lineEndingName: String { FileFormat.name(ofLineEnding: lineEnding) }

    /// A short name for the status line, e.g. „Semikolon“.
    var delimiterName: String { FileFormat.name(ofDelimiter: delimiter) }
}
