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

/// Dividing a table into several files, and putting several together.
enum SplitAndMerge {
    /// A file to be: what its name gets attached, and the records that go into it.
    typealias Part = (suffix: String, records: [Int])

    static func parts(of records: [Int], size: Int) -> [Part] {
        let size = max(1, size)
        let starts = Array(stride(from: 0, to: records.count, by: size))
        // Numbers of one length keep the files in order.
        let digits = String(starts.count).count
        return starts.enumerated().map { number, start in
            let text = String(number + 1)
            return (String(repeating: "0", count: digits - text.count) + text,
                    Array(records[start..<min(start + size, records.count)]))
        }
    }

    /// One part per value, in the order the values first occur.
    static func parts(of records: [Int], value: (Int) -> String) -> [Part] {
        var order: [String] = []
        var grouped: [String: [Int]] = [:]
        for record in records {
            let key = value(record)
            if grouped[key] == nil { order.append(key) }
            grouped[key, default: []].append(record)
        }
        return order.map { ($0, grouped[$0]!) }
    }

    /// A value as part of a file name.
    static func fileNamePart(_ value: String, empty: String) -> String {
        let cleaned = String(value.map { "/:\\".contains($0) || $0.isNewline || $0 == "\t" || $0 == "\0" ? "-" : $0 })
            .trimmingCharacters(in: .whitespaces)
        var name = String(cleaned.prefix(60))
        // The name of a file has 255 bytes at most.
        while name.utf8.count > 150 { name.removeLast() }
        return name.isEmpty ? empty : name
    }

    /// The rows of the other files behind those of the table. With a header row the columns go by
    /// their names, unknown ones are added at the right; without, they go by position.
    static func merge(_ table: [[String]], with files: [[[String]]], header: Bool) -> [[String]] {
        var files = files
        var result = table
        // An empty table takes the first file as it is.
        if result == [[""]], !files.isEmpty { result = files.removeFirst() }
        guard header else { return result + files.flatMap { $0 } }
        guard !result.isEmpty else { return result }
        func key(_ name: String) -> String { name.trimmingCharacters(in: .whitespaces).lowercased() }
        var names = result[0]
        let width = result.map(\.count).max() ?? 0
        names += Array(repeating: "", count: width - names.count)
        for file in files {
            guard let fileNames = file.first else { continue }
            var taken = Set<Int>()
            let fileWidth = file.map(\.count).max() ?? 0
            let targets = (0..<fileWidth).map { column -> Int in
                let name = column < fileNames.count ? fileNames[column] : ""
                let found: Int?
                if key(name).isEmpty {
                    // Columns without a name can only go by their place.
                    found = column < names.count && key(names[column]).isEmpty && !taken.contains(column) ? column : nil
                } else {
                    found = names.indices.first { key(names[$0]) == key(name) && !taken.contains($0) }
                }
                let target = found ?? names.count
                if found == nil { names.append(name) }
                taken.insert(target)
                return target
            }
            for row in file.dropFirst() {
                var record = Array(repeating: "", count: names.count)
                for (column, value) in row.enumerated() { record[targets[column]] = value }
                result.append(record)
            }
        }
        if names.count > result[0].count { result[0] = names }
        return result
    }
}
