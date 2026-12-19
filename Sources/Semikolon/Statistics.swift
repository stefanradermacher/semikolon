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

/// Figures for a list of numbers, given as values with how often each occurs.
struct NumberStatistics {
    let count: Int
    let sum, mean, median, firstQuartile, thirdQuartile: Double
    /// Of a sample (divided by n − 1); nil below two numbers.
    let variance, standardDeviation: Double?

    init?(_ weighted: [(value: Double, count: Int)]) {
        let entries = weighted.filter { $0.count > 0 }.sorted { $0.value < $1.value }
        let n = entries.reduce(0) { $0 + $1.count }
        guard n > 0 else { return nil }
        count = n
        // The cumulative count ends at each entry, so that the k-th smallest number is found by search.
        var ends: [Int] = []
        var running = 0
        var total = 0.0
        for entry in entries {
            running += entry.count
            ends.append(running)
            total += entry.value * Double(entry.count)
        }
        sum = total
        let average = total / Double(n)
        mean = average
        func number(_ k: Int) -> Double {
            var low = 0, high = ends.count - 1
            while low < high {
                let middle = (low + high) / 2
                if ends[middle] > k { high = middle } else { low = middle + 1 }
            }
            return entries[low].value
        }
        // Between the neighbors where the position falls (as Excel's QUARTILE.INC).
        func quantile(_ share: Double) -> Double {
            let position = share * Double(n - 1)
            let below = Int(position.rounded(.down)), above = Int(position.rounded(.up))
            let low = number(below)
            return below == above ? low : low + (number(above) - low) * (position - Double(below))
        }
        median = quantile(0.5)
        firstQuartile = quantile(0.25)
        thirdQuartile = quantile(0.75)
        if n > 1 {
            let squares = entries.reduce(0.0) { $0 + Double($1.count) * ($1.value - average) * ($1.value - average) }
            let result = squares / Double(n - 1)
            variance = result
            standardDeviation = result.squareRoot()
        } else {
            variance = nil
            standardDeviation = nil
        }
    }

    init?(_ numbers: [Double]) {
        var counts: [Double: Int] = [:]
        for number in numbers { counts[number, default: 0] += 1 }
        self.init(counts.map { (value: $0.key, count: $0.value) })
    }
}
