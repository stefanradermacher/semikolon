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

/// What a column holds: how often each value occurs, and a few figures.
struct ColumnSummary {
    /// Every different value with its count, in the order a sort would give; the empty one last.
    let values: [(value: String, count: Int)]
    let total: Int
    let empty: Int
    /// The smallest and the largest, read as numbers or dates where all filled cells are such.
    let minimum, maximum: String?
    /// Only for numbers.
    let sum, mean: Double?
    /// Median, quartiles, and spread; only for numbers.
    let statistics: NumberStatistics?
    /// The value that occurs most often (the first of them if several), if it occurs more than once.
    let mode: (value: String, count: Int)?

    var distinct: Int { values.count - (empty > 0 ? 1 : 0) }

    init<Values: Sequence>(_ cells: Values) where Values.Element == String {
        var counts: [String: Int] = [:]
        var total = 0
        for cell in cells {
            counts[cell, default: 0] += 1
            total += 1
        }
        self.total = total
        empty = counts.removeValue(forKey: "") ?? 0
        let keys = Array(counts.keys)
        var sorted = CellValue.order(of: keys, ascending: true).map { (value: keys[$0], count: counts[keys[$0]]!) }
        minimum = sorted.first?.value
        maximum = sorted.last?.value
        let decimalComma = CellValue.usesDecimalComma(keys)
        var sum = 0.0, numeric = !sorted.isEmpty
        var numbers: [(value: Double, count: Int)] = []
        for entry in sorted {
            guard let number = CellValue.number(entry.value, decimalComma: decimalComma) else {
                numeric = false
                break
            }
            sum += number * Double(entry.count)
            numbers.append((number, entry.count))
        }
        self.sum = numeric ? sum : nil
        mean = numeric ? sum / Double(total - empty) : nil
        statistics = numeric ? NumberStatistics(numbers) : nil
        mode = sorted.max { $0.count < $1.count }.flatMap { $0.count > 1 ? $0 : nil }
        if empty > 0 { sorted.append(("", empty)) }
        values = sorted
    }
}
