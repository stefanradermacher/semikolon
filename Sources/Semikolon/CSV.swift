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

/// Reading and writing delimited text: RFC 4180 with the usual relaxations (quotes only count at the
/// start of a field, CR, LF and CRLF all end a record, records may have different lengths).
enum CSV {
    static let comma = UInt8(ascii: ",")
    static let semicolon = UInt8(ascii: ";")
    static let tab = UInt8(ascii: "\t")
    static let pipe = UInt8(ascii: "|")
    static let candidates = [comma, semicolon, tab, pipe]

    private static let quote = UInt8(ascii: "\"")
    private static let lf = UInt8(ascii: "\n")
    private static let cr = UInt8(ascii: "\r")

    /// `progress` is told now and then how much of the text is done, from 0 to 1.
    static func parse(_ bytes: [UInt8], delimiter: UInt8, notes: ParseNotes? = nil, progress: ((Double) -> Void)? = nil) -> [[String]] {
        var rows: [[String]] = []
        var row: [String] = []
        var field: [UInt8] = []
        var inQuotes = false
        /// The field was quoted and the quote is closed again.
        var closed = false
        var quotedField = false
        var quotedRecord = false
        /// The record in which the open quote stands.
        var opened = 0
        var i = 0
        let count = bytes.count

        func endField() {
            notes?.cell(column: row.count, quoted: quotedField, header: rows.isEmpty)
            quotedField = false
            row.append(String(decoding: field, as: UTF8.self))
            field.removeAll(keepingCapacity: true)
            closed = false
        }

        var mark = progress == nil ? Int.max : 0
        while i < count {
            if i >= mark {
                progress?(Double(i) / Double(count))
                mark = i + count / 50 + 1
            }
            let byte = bytes[i]
            if inQuotes {
                if byte == quote {
                    if i + 1 < count, bytes[i + 1] == quote {
                        field.append(quote)
                        i += 1
                    } else {
                        inQuotes = false
                        closed = true
                    }
                } else {
                    field.append(byte)
                }
            } else if byte == quote, field.isEmpty, !closed {
                inQuotes = true
                quotedField = true
                quotedRecord = true
                opened = rows.count
            } else if byte == delimiter {
                endField()
            } else if byte == lf || byte == cr {
                let end = i
                if byte == cr, i + 1 < count, bytes[i + 1] == lf { i += 1 }
                endField()
                notes?.records.append((end, i + 1, quotedRecord))
                quotedRecord = false
                rows.append(row)
                row = []
            } else {
                if closed || byte == quote {
                    quotedRecord = true
                    notes?.strayQuotes.add(record: rows.count, column: row.count)
                }
                field.append(byte)
            }
            i += 1
        }
        if inQuotes { notes?.unclosedQuote.add(record: opened, column: row.count) }
        if !field.isEmpty || !row.isEmpty || inQuotes || closed {
            endField()
            notes?.records.append((count, count, quotedRecord))
            rows.append(row)
        }
        return rows
    }

    /// The delimiter that splits the start of the text into the most consistent columns.
    static func detectDelimiter(_ bytes: [UInt8]) -> UInt8 {
        let sample = Array(bytes.prefix(64 * 1024))
        var best = comma
        var bestScore = 0.0
        for delimiter in candidates {
            let rows = parse(sample, delimiter: delimiter).prefix(100)
            guard let first = rows.first?.count, first > 1 else { continue }
            let consistent = rows.filter { $0.count == first }.count
            let share = Double(consistent) / Double(rows.count)
            guard share >= 0.5 else { continue }
            let score = share * Double(first)
            if score > bestScore {
                bestScore = score
                best = delimiter
            }
        }
        return best
    }

    /// The line ending of the first line; LF if there is none.
    static func detectLineEnding(_ bytes: [UInt8]) -> String {
        guard let index = bytes.firstIndex(where: { $0 == lf || $0 == cr }) else { return "\n" }
        if bytes[index] == lf { return "\n" }
        return index + 1 < bytes.count && bytes[index + 1] == lf ? "\r\n" : "\r"
    }

    /// With the spelling of a file, records that were not changed come out as they were read.
    static func serialize(_ rows: [[String]], delimiter: UInt8, lineEnding: String, endsWithNewline: Bool,
                          spelling: Spelling = Spelling()) -> String {
        if rows == [[""]], spelling.records[[""]] == nil { return "" }  // an empty table is an empty file
        // The text of a record only counts while the separator is still the one it was read with.
        let records = spelling.delimiter == delimiter ? spelling.records : [:]
        var used: [[String]: Int] = [:]
        var text = ""
        for (index, row) in rows.enumerated() {
            let isLast = index == rows.count - 1
            var end = lineEnding
            if !records.isEmpty, let kept = records[row], case let turn = used[row, default: 0],
               case let record = kept[min(turn, kept.count - 1)], !record.open || isLast {
                used[row] = turn + 1
                text += record.text
                if lineEnding == spelling.lineEnding, let own = record.end { end = own }
            } else {
                text += line(row, delimiter: delimiter, quoted: spelling.quoted(header: index == 0))
            }
            if !isLast || endsWithNewline { text += end }
        }
        return text
    }

    /// A record as Semikolon writes it: quotes where they are needed, and in the columns named.
    static func line(_ row: [String], delimiter: UInt8, quoted: [Bool]) -> String {
        // A single empty cell without quotes would read back as nothing.
        if row == [""] { return "\"\"" }
        var text = ""
        for (column, field) in row.enumerated() {
            if column > 0 { text.unicodeScalars.append(UnicodeScalar(delimiter)) }
            text += escape(field, delimiter: delimiter, always: column < quoted.count && quoted[column])
        }
        return text
    }

    private static func escape(_ field: String, delimiter: UInt8, always: Bool) -> String {
        let needsQuotes = always || field.utf8.contains { $0 == delimiter || $0 == quote || $0 == lf || $0 == cr }
        guard needsQuotes else { return field }
        return "\"" + field.replacingOccurrences(of: "\"", with: "\"\"") + "\""
    }

    /// A, B, … Z, AA, AB, … like a spreadsheet.
    static func columnName(_ index: Int) -> String {
        var number = index + 1
        var name = ""
        while number > 0 {
            let remainder = (number - 1) % 26
            name = String(UnicodeScalar(UInt8(65 + remainder))) + name
            number = (number - 1) / 26
        }
        return name
    }
}
