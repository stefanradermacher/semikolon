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
import SQLite3

/// What can be offered while a query is typed, besides the names of tables and columns.
enum SQLCompletion {
    /// The words SQLite knows as keywords, in capitals.
    static let keywords: [String] = (0..<sqlite3_keyword_count()).compactMap { index in
        var name: UnsafePointer<CChar>?
        var length: Int32 = 0
        guard sqlite3_keyword_name(index, &name, &length) == SQLITE_OK, let name else { return nil }
        return String(decoding: UnsafeRawBufferPointer(start: name, count: Int(length)), as: UTF8.self)
    }.filter { $0.count > 1 }.sorted()

    /// What fits the beginning of a word: names first, then functions, then keywords. After `table.` only the
    /// columns of that table. Keywords follow the case the word was begun in.
    static func candidates(partial: String, afterTable table: String?, tables: [String], columnsOf: [String: [String]]) -> [String] {
        var found: [String]
        if let table {
            found = columnsOf[SQLNames.fold(table)] ?? []
        } else {
            let columns = tables.flatMap { columnsOf[SQLNames.fold($0)] ?? [] }
            let lower = partial.lowercased() == partial
            found = tables + columns
            // A name that is written out in full wants nothing else, `data` not `database`.
            if !found.contains(where: { $0.lowercased() == partial.lowercased() }) {
                found += functions.map { $0 + "(" } + keywords.map { lower ? $0.lowercased() : $0 }
            }
        }
        let wanted = partial.lowercased()
        var seen = Set<String>()
        return found.filter { $0.lowercased().hasPrefix(wanted) && $0.lowercased() != wanted && seen.insert($0).inserted }
    }

    static let functions = [
        "abs", "avg", "cast", "coalesce", "count", "date", "datetime", "group_concat", "ifnull", "iif", "instr", "length",
        "lower", "ltrim", "max", "min", "nullif", "printf", "random", "replace", "round", "rtrim", "strftime", "substr",
        "sum", "time", "total", "trim", "typeof", "upper",
    ]
}
