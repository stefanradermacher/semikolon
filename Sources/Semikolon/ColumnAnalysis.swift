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

/// One row of figures for each column of a table: type, empty cells, extremes, and oddities.
enum ColumnAnalysis {
    static var header: [String] {
        [String(localized: "Spalte"), String(localized: "Typ"), String(localized: "Gefüllt"), String(localized: "Leer"),
         String(localized: "Leer in %"), String(localized: "Verschieden"), String(localized: "Minimum"), String(localized: "Maximum"),
         String(localized: "Mittelwert"), String(localized: "Median"), String(localized: "Kürzeste Länge"),
         String(localized: "Längste Länge"), String(localized: "Hinweise")]
    }

    private enum Kind { case date, integer, decimal, text }

    private static let leadingZero = try! NSRegularExpression(pattern: #"\A[+-]?0\d"#)

    /// A value is read as a number or date only if the file keeps it plainly: 01067 stays text.
    private static func kind(of value: String, decimalComma: Bool) -> Kind {
        let range = NSRange(location: 0, length: value.utf16.count)
        if leadingZero.firstMatch(in: value, range: range) != nil { return .text }
        if CellValue.date(value) != nil { return .date }
        guard let number = CellValue.number(value, decimalComma: decimalComma) else { return .text }
        return number == number.rounded() && !value.contains(decimalComma ? "," : ".") ? .integer : .decimal
    }

    private static func format(_ number: Double, decimalComma: Bool) -> String {
        let text = number.formatted(.number.grouping(.never).precision(.fractionLength(0...4)).locale(Locale(identifier: "en_US")))
        return decimalComma ? text.replacingOccurrences(of: ".", with: ",") : text
    }

    /// The figures of one column, in the order of `header`; `cells` are the values below the header row.
    static func row(name: String, cells: [String]) -> [String] {
        let summary = ColumnSummary(cells)
        let filled = summary.total - summary.empty
        let filledValues = summary.values.filter { !$0.value.isEmpty }
        let decimalComma = CellValue.usesDecimalComma(filledValues.map(\.value))

        var counts: [Kind: Int] = [:]
        var whitespace = 0
        var shortest = Int.max, longest = 0
        for entry in filledValues {
            counts[kind(of: entry.value, decimalComma: decimalComma), default: 0] += entry.count
            if entry.value != entry.value.trimmingCharacters(in: .whitespacesAndNewlines) { whitespace += entry.count }
            shortest = min(shortest, entry.value.count)
            longest = max(longest, entry.value.count)
        }
        let numbers = (counts[.integer] ?? 0) + (counts[.decimal] ?? 0)
        let type: String
        var notes: [String] = []
        if filled == 0 {
            type = String(localized: "leer")
        } else if counts[.date] == filled {
            type = String(localized: "Datum")
        } else if counts[.integer] == filled {
            type = String(localized: "Ganzzahl")
        } else if numbers == filled {
            type = String(localized: "Dezimalzahl")
        } else if counts[.text] == filled {
            type = String(localized: "Text")
        } else {
            type = String(localized: "gemischt")
            let text = counts[.text] ?? 0
            if numbers > 0 && text > 0 && numbers + text == filled {
                notes.append(String(localized: "\(text) Textwerte zwischen Zahlen"))
            } else {
                notes.append(String(localized: "Zahlen, Daten und Text gemischt"))
            }
        }
        if filled == 0 { notes.append(String(localized: "Spalte ist leer")) }
        if whitespace > 0 { notes.append(String(localized: "\(whitespace) Werte mit Leerzeichen am Rand")) }
        if summary.distinct == 1 && filled > 1 { notes.append(String(localized: "nur ein Wert")) }
        if summary.distinct == filled && filled > 1 { notes.append(String(localized: "alle Werte verschieden")) }

        // A column of postal codes with a few leading zeros is no column of numbers, whatever the sum says.
        let numeric = summary.statistics != nil && numbers == filled
        let share = summary.total == 0 ? 0 : Double(summary.empty) / Double(summary.total) * 100
        return [
            name, type, filled.formatted(.number.grouping(.never)), summary.empty.formatted(.number.grouping(.never)),
            format(share, decimalComma: decimalComma), summary.distinct.formatted(.number.grouping(.never)),
            summary.minimum ?? "", summary.maximum ?? "",
            numeric ? format(summary.mean ?? 0, decimalComma: decimalComma) : "",
            numeric ? format(summary.statistics?.median ?? 0, decimalComma: decimalComma) : "",
            filled == 0 ? "" : String(shortest), filled == 0 ? "" : String(longest),
            notes.joined(separator: "; "),
        ]
    }

    /// All columns, at once on all cores; `progress` is told how many are done.
    static func rows(names: [String], table: [[String]], skipping headerRows: Int, progress: @escaping (Int) -> Void) -> [[String]] {
        let count = names.count
        var result = [[String]](repeating: [], count: count)
        let lock = NSLock()
        var done = 0
        let data = table.dropFirst(headerRows)
        result.withUnsafeMutableBufferPointer { buffer in
            let pointer = buffer
            DispatchQueue.concurrentPerform(iterations: count) { column in
                let cells = data.map { column < $0.count ? $0[column] : "" }
                let line = row(name: names[column], cells: cells)
                lock.lock()
                pointer[column] = line
                done += 1
                let finished = done
                lock.unlock()
                progress(finished)
            }
        }
        return result
    }
}
