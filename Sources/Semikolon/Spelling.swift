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

/// How a file wrote its cells, so that saving leaves alone what was not changed: which columns it
/// put in quotes, and the text of every record that differs from what these rules would give.
/// Records are found again by their cells, so they keep their spelling when they are moved or
/// sorted, and get it back when a change is undone.
struct Spelling {
    struct Record {
        let text: String
        /// The line ending, where it is not the usual one of the file.
        let end: String?
        /// A quote that is never closed: only good as the last record.
        let open: Bool
    }

    /// The separator and line ending the records were read with.
    private(set) var delimiter = CSV.comma
    private(set) var lineEnding = "\n"
    private var headerQuoted: [Bool] = []
    private var bodyQuoted: [Bool] = []
    private(set) var records: [[String]: [Record]] = [:]

    init() {}

    init(bytes: [UInt8], rows: [[String]], notes: ParseNotes, delimiter: UInt8, lineEnding: String) {
        self.delimiter = delimiter
        self.lineEnding = lineEnding
        headerQuoted = notes.headerQuoted
        bodyQuoted = zip(notes.quotedCells, notes.cells).map { $1 > 0 && $0 == $1 }

        let usual = Array(lineEnding.utf8)
        func record(_ index: Int) -> Record {
            let start = index == 0 ? 0 : notes.records[index - 1].next
            let span = notes.records[index]
            let end = bytes[span.end..<span.next]
            return Record(text: String(decoding: bytes[start..<span.end], as: UTF8.self),
                          end: end.isEmpty || end.elementsEqual(usual) ? nil : String(decoding: end, as: UTF8.self),
                          open: index == notes.records.count - 1 && notes.unclosedQuote.count > 0)
        }

        let plain = !headerQuoted.contains(true) && !bodyQuoted.contains(true)
        var special: Set<[String]> = []
        for (index, row) in rows.enumerated() where index < notes.records.count {
            let span = notes.records[index]
            // Most records have no quotes and the usual ending: nothing to look at.
            if plain, !span.quoted, row != [""],
               span.next == span.end || bytes[span.end..<span.next].elementsEqual(usual) { continue }
            let written = record(index)
            if written.end != nil || written.open
                || written.text != CSV.line(row, delimiter: delimiter, quoted: quoted(header: index == 0)) {
                special.insert(row)
            }
        }
        guard !special.isEmpty else { return }
        // All records with these cells, in their order, so that each gets its own spelling back.
        for (index, row) in rows.enumerated() where index < notes.records.count && special.contains(row) {
            records[row, default: []].append(record(index))
        }
    }

    /// The columns to put in quotes.
    func quoted(header: Bool) -> [Bool] { header ? headerQuoted : bodyQuoted }

    /// The rules for a part of the columns only.
    func picking(_ columns: [Int]) -> Spelling {
        var part = self
        part.headerQuoted = columns.map { $0 < headerQuoted.count && headerQuoted[$0] }
        part.bodyQuoted = columns.map { $0 < bodyQuoted.count && bodyQuoted[$0] }
        return part
    }
}

/// The line `sep=;` with which Excel names the separator ahead of the table.
struct SeparatorLine {
    let delimiter: UInt8
    let end: String
    /// How many bytes the line takes, with its ending.
    let length: Int

    init?(_ bytes: [UInt8]) {
        guard bytes.count >= 5, String(decoding: bytes.prefix(4), as: UTF8.self).lowercased() == "sep=",
              CSV.candidates.contains(bytes[4]) else { return nil }
        let rest = bytes.dropFirst(5).prefix(2)
        if rest.isEmpty {
            end = ""
        } else if rest.first == UInt8(ascii: "\n") {
            end = "\n"
        } else if rest.first == UInt8(ascii: "\r") {
            end = rest.dropFirst().first == UInt8(ascii: "\n") ? "\r\n" : "\r"
        } else {
            return nil
        }
        delimiter = bytes[4]
        length = 5 + end.utf8.count
    }
}
