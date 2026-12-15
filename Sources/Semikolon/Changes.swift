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

import Foundation

/// What the table looked like when it was opened or last saved, and which row and column of that
/// state each row and column of the table now is. With that, a cell counts as changed when it holds
/// something else than its original did; moving or sorting does not change anything.
struct Changes {
    /// The table as it was. Rows are shared with the current table until one of them is edited.
    private(set) var original: [[String]] = [[""]]
    /// For every row of the table the row it was, or -1 where it is new.
    private(set) var rowOrigin: [Int32] = [0]
    private(set) var columnOrigin: [Int32] = [0]

    init() {}

    /// A table that is as it should be: nothing is changed.
    init(rows: [[String]], columnCount: Int) {
        original = rows
        rowOrigin = Array(0..<Int32(rows.count))
        columnOrigin = Array(0..<Int32(columnCount))
    }

    /// The origin as it was before a change, to be put back by undoing it.
    struct Origin {
        fileprivate let rows: [Int32]
        fileprivate let columns: [Int32]
    }

    var origin: Origin { Origin(rows: rowOrigin, columns: columnOrigin) }

    mutating func restore(_ origin: Origin) {
        rowOrigin = origin.rows
        columnOrigin = origin.columns
    }

    /// Follows a change of rows and columns; items that came are new.
    mutating func follow(records: CSVDocument.IndexChange, columns: CSVDocument.IndexChange, rowCount: Int, columnCount: Int) {
        rowOrigin = Self.follow(rowOrigin, records, count: rowCount)
        columnOrigin = Self.follow(columnOrigin, columns, count: columnCount)
    }

    private static func follow(_ ids: [Int32], _ change: CSVDocument.IndexChange, count: Int) -> [Int32] {
        var result = ids
        switch change {
        case .none:
            break
        case .reordered(let order):
            result = order.map { $0 < ids.count ? ids[$0] : -1 }
        case .replaced(let removed, let inserted):
            for index in removed.reversed() where index < result.count { result.remove(at: index) }
            for index in inserted { result.insert(-1, at: min(index, result.count)) }
        }
        if result.count < count { result += Array(repeating: -1, count: count - result.count) }
        if result.count > count { result.removeLast(result.count - count) }
        return result
    }

    // MARK: Asking

    enum Kind: Equatable {
        case edited(original: String)
        case newRow
        case newColumn

        var isEdit: Bool {
            if case .edited = self { return true }
            return false
        }
    }

    /// How the cell differs from the original; nil if it does not.
    func kind(row: Int, column: Int, value: String) -> Kind? {
        guard row < rowOrigin.count, column < columnOrigin.count else { return nil }
        let was = rowOrigin[row], now = columnOrigin[column]
        if was < 0 { return .newRow }
        if now < 0 { return .newColumn }
        let before = Self.value(original, Int(was), Int(now))
        return before == value ? nil : .edited(original: before)
    }

    private static func value(_ rows: [[String]], _ row: Int, _ column: Int) -> String {
        guard row < rows.count, column < rows[row].count else { return "" }
        return rows[row][column]
    }

    var rowsAreOriginal: Bool { rowOrigin == Array(0..<Int32(original.count)) }
    var columnsAreOriginal: Bool {
        columnOrigin == Array(0..<Int32(max(1, original.map(\.count).max() ?? 1)))
    }

    func isNewRow(_ row: Int) -> Bool { row < rowOrigin.count && rowOrigin[row] < 0 }

    /// The cells of these rows that hold something else than they did, with what they held.
    func edits(in rows: [[String]], records: Range<Int>) -> [(record: Int, column: Int, value: String)] {
        var result: [(record: Int, column: Int, value: String)] = []
        for record in records where record < rows.count && record < rowOrigin.count && rowOrigin[record] >= 0 {
            for column in columnOrigin.indices where columnOrigin[column] >= 0 {
                let now = column < rows[record].count ? rows[record][column] : ""
                let before = Self.value(original, Int(rowOrigin[record]), Int(columnOrigin[column]))
                if now != before { result.append((record, column, before)) }
            }
        }
        return result
    }

    /// Whether any cell of this record holds something else than it did.
    func hasEdits(in rows: [[String]], record: Int) -> Bool {
        guard record < rows.count, record < rowOrigin.count, rowOrigin[record] >= 0 else { return false }
        for column in columnOrigin.indices where columnOrigin[column] >= 0 {
            let now = column < rows[record].count ? rows[record][column] : ""
            if now != Self.value(original, Int(rowOrigin[record]), Int(columnOrigin[column])) { return true }
        }
        return false
    }

    // MARK: Summary

    struct Summary: Equatable {
        var edited = 0
        var newRows = 0
        var newColumns = 0
        var deletedRows = 0
        var deletedColumns = 0
        /// Where something changed, in reading order: edited cells, the first cell of new rows, and
        /// the top cell of new columns. Not more than `limit`.
        var places: [Place] = []

        struct Place: Equatable {
            var record: Int32
            var column: Int32
        }

        static let limit = 200_000

        var isEmpty: Bool { edited + newRows + newColumns + deletedRows + deletedColumns == 0 }
    }

    /// Counts everything that is different. The work of a moment even for a large table; it runs off the
    /// main thread on a copy.
    func summary(of rows: [[String]]) -> Summary {
        var summary = Summary()
        summary.newRows = rowOrigin.count(where: { $0 < 0 })
        summary.newColumns = columnOrigin.count(where: { $0 < 0 })
        summary.deletedRows = max(0, original.count - (rowOrigin.count - summary.newRows))
        let kept = columnOrigin.count - summary.newColumns
        summary.deletedColumns = max(0, (original.map(\.count).max() ?? 0) - kept)
        let columns = columnOrigin.indices.filter { columnOrigin[$0] >= 0 }
        for record in rows.indices where record < rowOrigin.count {
            if rowOrigin[record] < 0 {
                if summary.places.count < Summary.limit { summary.places.append(.init(record: Int32(record), column: 0)) }
                continue
            }
            if record == 0, summary.places.count < Summary.limit {
                for column in columnOrigin.indices where columnOrigin[column] < 0 {
                    summary.places.append(.init(record: 0, column: Int32(column)))
                }
            }
            let before = Int(rowOrigin[record])
            let row = rows[record]
            for column in columns {
                let now = column < row.count ? row[column] : ""
                if now != Self.value(original, before, Int(columnOrigin[column])) {
                    summary.edited += 1
                    if summary.places.count < Summary.limit { summary.places.append(.init(record: Int32(record), column: Int32(column))) }
                }
            }
        }
        summary.places.sort { ($0.record, $0.column) < ($1.record, $1.column) }
        return summary
    }
}
