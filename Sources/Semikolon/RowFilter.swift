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

/// One condition on the values of a column.
struct FilterCondition: Equatable {
    enum Operator: String, CaseIterable {
        case equals, notEquals, oneOf, noneOf, contains, notContains, containsAny, containsNone, beginsWith, endsWith, regex
        case greater, less, between
        case isEmpty, isNotEmpty, isDuplicate, isUnique

        /// Compares with several values instead of one.
        var takesList: Bool { [.oneOf, .noneOf, .containsAny, .containsNone].contains(self) }

        var needsValue: Bool { !takesList && ![.isEmpty, .isNotEmpty, .isDuplicate, .isUnique].contains(self) }

        var title: String {
            switch self {
            case .equals: String(localized: "ist gleich")
            case .notEquals: String(localized: "ist nicht gleich")
            case .oneOf: String(localized: "ist einer von")
            case .noneOf: String(localized: "ist keiner von")
            case .containsAny: String(localized: "enthält einen von")
            case .containsNone: String(localized: "enthält keinen von")
            case .contains: String(localized: "enthält")
            case .notContains: String(localized: "enthält nicht")
            case .beginsWith: String(localized: "beginnt mit")
            case .endsWith: String(localized: "endet mit")
            case .regex: String(localized: "passt auf RegEx")
            case .greater: String(localized: "ist größer als")
            case .less: String(localized: "ist kleiner als")
            case .between: String(localized: "liegt zwischen")
            case .isEmpty: String(localized: "ist leer")
            case .isNotEmpty: String(localized: "ist nicht leer")
            case .isDuplicate: String(localized: "kommt mehrfach vor")
            case .isUnique: String(localized: "kommt nur einmal vor")
            }
        }
    }

    var column = 0
    var comparison = Operator.contains
    var value = ""
    /// The upper bound of „between“.
    var upper = ""
    /// For the comparisons with a list.
    var values: [String] = []
    /// The values were ticked in the list of the column: compared as they are, the empty one too.
    var exactCase = false
}

/// Which records to show: those for which all conditions hold, or at least one.
struct RowFilter: Equatable {
    var conditions: [FilterCondition] = []
    var matchesAll = true
    var caseSensitive = false

    /// The indexes of the records from `first` on that pass. Nil if no condition is complete yet:
    /// then nothing is filtered.
    func records(of rows: [[String]], from first: Int) -> [Int]? {
        let range = first..<max(first, rows.count)
        let tests = conditions.compactMap { test(for: $0, rows: rows, range: range) }
        guard !tests.isEmpty else { return nil }
        // The records are shared out among the processor's cores; the tests only read.
        let matchesAll = matchesAll, count = range.count
        let parts = max(1, min(count, ProcessInfo.processInfo.activeProcessorCount * 4))
        var found = [[Int]](repeating: [], count: parts)
        found.withUnsafeMutableBufferPointer { results in
            nonisolated(unsafe) let results = results
            nonisolated(unsafe) let tests = tests
            DispatchQueue.concurrentPerform(iterations: parts) { part in
                results[part] = (first + count * part / parts..<first + count * (part + 1) / parts).filter { record in
                    matchesAll ? tests.allSatisfy { $0(rows[record]) } : tests.contains { $0(rows[record]) }
                }
            }
        }
        return Array(found.joined())
    }

    /// The condition as a function of a record; nil while it is incomplete.
    private func test(for condition: FilterCondition, rows: [[String]], range: Range<Int>) -> (([String]) -> Bool)? {
        let column = condition.column, comparison = condition.comparison
        let value = condition.value, upper = condition.upper
        if comparison.needsValue, value.isEmpty { return nil }
        if comparison == .between, upper.isEmpty { return nil }
        let values = condition.values.filter { condition.exactCase || !$0.isEmpty }
        if comparison.takesList, values.isEmpty { return nil }
        func cell(_ record: [String]) -> String { column < record.count ? record[column] : "" }
        let options: String.CompareOptions = caseSensitive ? [] : .caseInsensitive

        switch comparison {
        case .oneOf, .noneOf:
            // The whole content of the cell.
            let caseSensitive = caseSensitive || condition.exactCase
            func key(_ text: String) -> String { caseSensitive ? text : text.lowercased() }
            let wanted = Set(values.map(key))
            return { wanted.contains(key(cell($0))) == (comparison == .oneOf) }
        case .containsAny, .containsNone:
            return { record in
                let text = cell(record)
                return values.contains { text.range(of: $0, options: options) != nil } == (comparison == .containsAny)
            }
        case .isEmpty:
            return { cell($0).isEmpty }
        case .isNotEmpty:
            return { !cell($0).isEmpty }
        case .isDuplicate, .isUnique:
            let caseSensitive = caseSensitive
            func key(_ text: String) -> String { caseSensitive ? text : text.lowercased() }
            var counts: [String: Int] = [:]
            for record in range { counts[key(cell(rows[record])), default: 0] += 1 }
            return { (counts[key(cell($0))] ?? 0 > 1) == (comparison == .isDuplicate) }
        case .contains:
            return { (cell($0) as NSString).range(of: value, options: options).location != NSNotFound }
        case .notContains:
            return { (cell($0) as NSString).range(of: value, options: options).location == NSNotFound }
        case .beginsWith:
            return { cell($0).range(of: value, options: options.union(.anchored)) != nil }
        case .endsWith:
            return { cell($0).range(of: value, options: options.union([.anchored, .backwards])) != nil }
        case .regex:
            guard let query = SearchQuery(value, caseSensitive: caseSensitive, wholeCell: false, isRegex: true) else { return nil }
            return { query.matches(cell($0)) }
        case .equals, .notEquals, .greater, .less, .between:
            let decimalComma = CellValue.usesDecimalComma(range.lazy.map { cell(rows[$0]) }.filter { !$0.isEmpty }.prefix(1000))
            // Numbers and dates are compared as such, everything else as text.
            let read: ((String) -> Double?)?
            let bounds = comparison == .between ? [value, upper] : [value]
            if bounds.allSatisfy({ CellValue.number($0, decimalComma: decimalComma) != nil }) {
                read = { CellValue.number($0, decimalComma: decimalComma) }
            } else if bounds.allSatisfy({ CellValue.date($0) != nil }) {
                read = { CellValue.date($0) }
            } else {
                read = nil
            }
            /// How the cell stands to a bound; nil if it is not of the bound's kind.
            func compare(_ text: String, _ bound: String) -> ComparisonResult? {
                if let read {
                    guard let a = read(text), let b = read(bound) else { return nil }
                    return a == b ? .orderedSame : a < b ? .orderedAscending : .orderedDescending
                }
                return text.isEmpty ? nil : text.compare(bound, options: options.union(.numeric), locale: .current)
            }
            switch comparison {
            case .equals: return { compare(cell($0), value) == .orderedSame }
            case .notEquals: return { compare(cell($0), value) != .orderedSame }
            case .greater: return { compare(cell($0), value) == .orderedDescending }
            case .less: return { compare(cell($0), value) == .orderedAscending }
            default:
                return { record in
                    guard let low = compare(cell(record), value), let high = compare(cell(record), upper) else { return false }
                    return low != .orderedAscending && high != .orderedDescending
                }
            }
        }
    }
}
