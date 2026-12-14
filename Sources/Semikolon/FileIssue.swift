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

/// Something that is wrong with a file as it was read, and where.
struct FileIssue {
    enum Kind: Equatable {
        /// Rows with another number of cells than most.
        case unevenRows(expected: Int)
        /// Quotes inside a cell that is not quoted, or text behind the closing quote.
        case strayQuote
        case unclosedQuote
        /// Bytes that are no characters in the encoding.
        case unreadable
    }

    let kind: Kind
    private(set) var places: [(record: Int, column: Int)] = []
    private(set) var count = 0

    /// More places than anyone will step through are only counted.
    private static let listed = 1000

    mutating func add(record: Int, column: Int) {
        // One row counts once.
        guard places.last?.record != record else { return }
        count += 1
        if places.count < Self.listed { places.append((record, column)) }
    }

    /// What the parser noticed, and what can be seen from the rows themselves.
    static func find(in rows: [[String]], parsed: ParseNotes, replacements: Bool) -> [FileIssue] {
        var tally: [Int: Int] = [:]
        for row in rows { tally[row.count, default: 0] += 1 }
        let expected = tally.max { ($0.value, $0.key) < ($1.value, $1.key) }?.key ?? 0
        var uneven = FileIssue(kind: .unevenRows(expected: expected))
        var unreadable = FileIssue(kind: .unreadable)
        for (record, row) in rows.enumerated() {
            if row.count != expected { uneven.add(record: record, column: max(0, min(row.count, expected) - 1)) }
            if replacements, let column = row.firstIndex(where: { $0.unicodeScalars.contains("\u{FFFD}") }) {
                unreadable.add(record: record, column: column)
            }
        }
        return [parsed.unclosedQuote, parsed.strayQuotes, uneven, unreadable].filter { $0.count > 0 }
    }
}

/// Filled by the parser while it reads.
final class ParseNotes {
    var strayQuotes = FileIssue(kind: .strayQuote)
    var unclosedQuote = FileIssue(kind: .unclosedQuote)
    /// Where each record ends and the next begins, and whether there is a quote in it.
    var records: [(end: Int, next: Int, quoted: Bool)] = []
    /// Per column below the first record: how many cells there are and how many were quoted.
    var cells: [Int] = []
    var quotedCells: [Int] = []
    /// Which cells of the first record were quoted.
    var headerQuoted: [Bool] = []

    func cell(column: Int, quoted: Bool, header: Bool) {
        if header {
            headerQuoted.append(quoted)
            return
        }
        if column >= cells.count {
            cells += Array(repeating: 0, count: column + 1 - cells.count)
            quotedCells += Array(repeating: 0, count: column + 1 - quotedCells.count)
        }
        cells[column] += 1
        if quoted { quotedCells[column] += 1 }
    }
}
