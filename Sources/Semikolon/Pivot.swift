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

/// A pivot table: the values of some columns as rows, those of another as columns, and in the cells
/// a figure of a third column.
enum Pivot {
    enum Function: Int, CaseIterable {
        case count, sum, mean, minimum, maximum, median

        var title: String {
            switch self {
            case .count: return String(localized: "Anzahl")
            case .sum: return String(localized: "Summe")
            case .mean: return String(localized: "Mittelwert")
            case .minimum: return String(localized: "Minimum")
            case .maximum: return String(localized: "Maximum")
            case .median: return String(localized: "Median")
            }
        }
    }

    struct Setup {
        /// One or two columns whose values give the rows.
        var rows: [Int]
        var columns: Int?
        /// The column the figures come from; nil counts the records.
        var values: Int?
        var function: Function
        var totals: Bool
    }

    /// What goes into one cell: how many there were and, for numbers, their sum, extremes, and (if needed) list.
    struct Accumulator {
        var records = 0
        var numbers = 0
        var sum = 0.0
        var minimum = Double.infinity, maximum = -Double.infinity
        var list: [Double] = []

        mutating func add(_ number: Double?, keepList: Bool) {
            records += 1
            guard let number else { return }
            numbers += 1
            sum += number
            minimum = min(minimum, number)
            maximum = max(maximum, number)
            if keepList { list.append(number) }
        }

        mutating func merge(_ other: Accumulator) {
            records += other.records
            numbers += other.numbers
            sum += other.sum
            minimum = min(minimum, other.minimum)
            maximum = max(maximum, other.maximum)
            list += other.list
        }

        /// The figure for a function; nil where there are no numbers (a count is always there).
        func number(_ function: Function) -> Double? {
            if function == .count { return Double(records) }
            guard numbers > 0 else { return nil }
            switch function {
            case .sum: return sum
            case .mean: return sum / Double(numbers)
            case .minimum: return minimum
            case .maximum: return maximum
            case .median: return NumberStatistics(list)?.median
            case .count: return nil
            }
        }

        func result(_ function: Function, decimalComma: Bool, counting: Bool) -> String {
            // Counting counts what is filled (the empty ones were left out), numbers or not.
            if function == .count { return String(records) }
            guard numbers > 0 else { return "" }
            switch function {
            case .sum: return ColumnAnalysis.format(sum, decimalComma: decimalComma)
            case .mean: return ColumnAnalysis.format(sum / Double(numbers), decimalComma: decimalComma)
            case .minimum: return ColumnAnalysis.format(minimum, decimalComma: decimalComma)
            case .maximum: return ColumnAnalysis.format(maximum, decimalComma: decimalComma)
            case .median: return NumberStatistics(list).map { ColumnAnalysis.format($0.median, decimalComma: decimalComma) } ?? ""
            case .count: return ""
            }
        }
    }

    static var emptyTitle: String { String(localized: "(leer)") }

    /// Positions of the values as a sort would put them, to order rows and columns.
    private static func ranks(_ values: Set<String>) -> [String: Int] {
        let list = Array(values)
        var ranks: [String: Int] = [:]
        for (position, index) in CellValue.order(of: list, ascending: true).enumerated() { ranks[list[index]] = position }
        return ranks
    }

    /// The table: a header row, then a row for each combination of the row columns. `records` are the data rows;
    /// `names` the titles of all columns.
    static func build(records: [[String]], names: [String], setup: Setup) -> [[String]] {
        func cell(_ record: [String], _ column: Int) -> String { column < record.count ? record[column] : "" }
        let keepList = setup.function == .median
        let counting = setup.values == nil
        var decimalComma = false
        if let column = setup.values {
            decimalComma = CellValue.usesDecimalComma(records.lazy.map { cell($0, column) }.filter { !$0.isEmpty }.prefix(2000))
        }

        var table: [[String]: [String: Accumulator]] = [:]
        var rowTotals: [[String]: Accumulator] = [:]
        var columnTotals: [String: Accumulator] = [:]
        var grand = Accumulator()
        var rowValues = Array(repeating: Set<String>(), count: setup.rows.count)
        var columnValues = Set<String>()
        for record in records {
            let key = setup.rows.map { cell(record, $0) }
            let across = setup.columns.map { cell(record, $0) } ?? ""
            var number: Double?
            if let column = setup.values {
                let text = cell(record, column)
                number = text.isEmpty ? nil : CellValue.number(text, decimalComma: decimalComma)
                // A value that is no number does not count, but a missing one does not either.
                if text.isEmpty, setup.function == .count { continue }
            }
            table[key, default: [:]][across, default: Accumulator()].add(number, keepList: keepList)
            if setup.totals {
                rowTotals[key, default: Accumulator()].add(number, keepList: keepList)
                columnTotals[across, default: Accumulator()].add(number, keepList: keepList)
                grand.add(number, keepList: keepList)
            }
            for (index, value) in key.enumerated() { rowValues[index].insert(value) }
            columnValues.insert(across)
        }

        let rowRanks = rowValues.map(ranks)
        let keys = table.keys.sorted { first, second in
            for index in first.indices where first[index] != second[index] {
                return rowRanks[index][first[index]]! < rowRanks[index][second[index]]!
            }
            return false
        }
        let columnRanks = ranks(columnValues)
        let across = setup.columns == nil ? [""] : columnValues.sorted { columnRanks[$0]! < columnRanks[$1]! }

        func label(_ text: String) -> String { text.isEmpty ? emptyTitle : text }
        var header = setup.rows.map { names[$0] }
        if setup.columns == nil {
            header.append(setup.values.map { "\(setup.function.title) – \(names[$0])" } ?? Function.count.title)
        } else {
            header += across.map(label)
        }
        if setup.totals && setup.columns != nil { header.append(String(localized: "Gesamt")) }

        func format(_ accumulator: Accumulator?) -> String {
            accumulator?.result(setup.function, decimalComma: decimalComma, counting: counting) ?? (setup.function == .count ? "0" : "")
        }
        var result = [header]
        for key in keys {
            var line = key.map(label)
            line += across.map { format(table[key]?[$0]) }
            if setup.totals && setup.columns != nil { line.append(format(rowTotals[key])) }
            result.append(line)
        }
        if setup.totals {
            var line = [String(localized: "Gesamt")] + Array(repeating: "", count: setup.rows.count - 1)
            line += across.map { format(columnTotals[$0]) }
            // With no columns the one figure is the grand total itself.
            if setup.columns != nil { line.append(format(grand)) } else { line = [line[0]] + line.dropFirst().dropLast() + [format(grand)] }
            result.append(line)
        }
        return result
    }
}
