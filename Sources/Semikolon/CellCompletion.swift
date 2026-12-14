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

/// Completes what is typed into a cell from the values its column already holds.
struct CellCompletion {
    /// Whether the settings allow it; on unless switched off.
    static var isOn: Bool {
        get { UserDefaults.standard.object(forKey: "CellCompletion") as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: "CellCompletion") }
    }

    /// Enough to know the values of a column, and quickly counted.
    private static let scanned = 100_000

    private let values: [(value: String, count: Int)]

    init<Cells: Sequence>(_ cells: Cells) where Cells.Element == String {
        var counts: [String: Int] = [:]
        for cell in cells.prefix(Self.scanned) where !cell.isEmpty && !cell.contains(where: \.isNewline) {
            counts[cell, default: 0] += 1
        }
        // The most frequent first.
        values = counts.sorted { $0.value != $1.value ? $0.value > $1.value : $0.key < $1.key }.map { ($0.key, $0.value) }
    }

    /// What would follow the typed text, or nil.
    func rest(after typed: String) -> String? {
        guard !typed.isEmpty else { return nil }
        for entry in values {
            guard let found = entry.value.range(of: typed, options: [.anchored, .caseInsensitive]),
                  found.upperBound < entry.value.endIndex else { continue }
            return String(entry.value[found.upperBound...])
        }
        return nil
    }
}
