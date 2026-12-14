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

/// Reading cells as numbers and dates, for sorting and filtering.
enum CellValue {
    private static let commaNumber = try! NSRegularExpression(pattern: #"\A[+-]?(\d{1,3}(\.\d{3})+|\d+)(,\d+)?\z"#)
    private static let pointNumber = try! NSRegularExpression(pattern: #"\A[+-]?((\d{1,3}(,\d{3})+|\d+)(\.\d+)?|\.\d+)\z"#)
    /// Only a comma can be meant as the decimal sign here: 1.234,5 or 12,50.
    private static let surelyComma = try! NSRegularExpression(pattern: #"\A[^,]*\d,(\d{1,2}|\d{4,})\D*\z|\d\.\d{3},\d"#)
    private static let surelyPoint = try! NSRegularExpression(pattern: #"\A[^.]*\d\.(\d{1,2}|\d{4,})\D*\z|\d,\d{3}\.\d"#)

    private static func matches(_ expression: NSRegularExpression, _ text: String) -> Bool {
        expression.firstMatch(in: text, range: NSRange(location: 0, length: text.utf16.count)) != nil
    }

    /// Whether the numbers among these values are written with a decimal comma. Where they do not
    /// tell, the system's setting decides.
    static func usesDecimalComma<Values: Sequence>(_ values: Values) -> Bool where Values.Element == String {
        for value in values {
            if matches(surelyComma, value) { return true }
            if matches(surelyPoint, value) { return false }
        }
        return Locale.current.decimalSeparator == ","
    }

    static func number(_ text: String, decimalComma: Bool) -> Double? {
        var plain = text.filter { !$0.isWhitespace && !"€$£%".contains($0) }
        guard matches(decimalComma ? commaNumber : pointNumber, plain) else { return nil }
        if decimalComma {
            plain = plain.replacingOccurrences(of: ".", with: "").replacingOccurrences(of: ",", with: ".")
        } else {
            plain = plain.replacingOccurrences(of: ",", with: "")
        }
        return Double(plain)
    }

    /// A date, with or without a time, as a number that sorts like the moments themselves. Read are
    /// 2026-12-31, 31.12.2026, 31.12.26 and 12/31/2026.
    static func date(_ text: String) -> Double? {
        let parts = text.trimmingCharacters(in: .whitespaces).split(whereSeparator: { $0 == " " || $0 == "T" })
        guard let day = parts.first, parts.count <= 2 else { return nil }
        let year, month, dayOfMonth: Int
        func numbers(_ separator: Character) -> [Int]? {
            let pieces = day.split(separator: separator, omittingEmptySubsequences: false)
            let values = pieces.compactMap { $0.allSatisfy(\.isNumber) ? Int($0) : nil }
            return pieces.count == 3 && values.count == 3 ? values : nil
        }
        if let iso = numbers("-"), iso[0] > 999 {
            (year, month, dayOfMonth) = (iso[0], iso[1], iso[2])
        } else if let german = numbers(".") {
            (year, month, dayOfMonth) = (german[2] < 100 ? german[2] + (german[2] < 70 ? 2000 : 1900) : german[2], german[1], german[0])
        } else if let english = numbers("/"), english[2] > 999 {
            (year, month, dayOfMonth) = (english[2], english[0], english[1])
        } else {
            return nil
        }
        guard (1...12).contains(month), (1...31).contains(dayOfMonth) else { return nil }

        var time = [0, 0, 0]
        if parts.count == 2 {
            let pieces = parts[1].prefix(while: { $0.isNumber || $0 == ":" }).split(separator: ":")
            guard (2...3).contains(pieces.count) else { return nil }
            for (index, piece) in pieces.enumerated() { time[index] = Int(piece) ?? 0 }
        }
        let date = year * 10000 + month * 100 + dayOfMonth
        return Double(date) * 1_000_000 + Double(time[0] * 10000 + time[1] * 100 + time[2])
    }

    /// The order of the records when sorted by these values: numbers as numbers and dates as dates
    /// if all filled cells are such, else as text. Empty cells come last either way, and equal values
    /// keep their order.
    static func order(of values: [String], ascending: Bool) -> [Int] {
        let filled = values.filter { !$0.isEmpty }
        let decimalComma = usesDecimalComma(filled)
        var keys: [Double?] = []
        if filled.allSatisfy({ number($0, decimalComma: decimalComma) != nil }) {
            keys = values.map { number($0, decimalComma: decimalComma) }
        } else if filled.allSatisfy({ date($0) != nil }) {
            keys = values.map { date($0) }
        }
        return values.indices.sorted { first, second in
            if values[first].isEmpty || values[second].isEmpty {
                return values[first].isEmpty == values[second].isEmpty ? first < second : values[second].isEmpty
            }
            let comparison: ComparisonResult
            if keys.isEmpty {
                comparison = values[first].localizedStandardCompare(values[second])
            } else {
                let a = keys[first]!, b = keys[second]!
                comparison = a == b ? .orderedSame : a < b ? .orderedAscending : .orderedDescending
            }
            if comparison == .orderedSame { return first < second }
            return comparison == (ascending ? .orderedAscending : .orderedDescending)
        }
    }
}
