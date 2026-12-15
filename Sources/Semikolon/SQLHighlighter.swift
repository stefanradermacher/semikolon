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

/// Finds the parts of an SQL text that are to be colored: keywords, functions, names of the tables and
/// columns, strings, numbers, and comments.
enum SQLHighlighter {
    enum Kind { case keyword, function, name, string, number, comment }

    struct Span: Equatable {
        let range: NSRange
        let kind: Kind
    }

    /// `known` are the names of tables and columns, folded as `SQLNames.fold` does; they win over keywords,
    /// so that a column called `key` is not taken for one.
    static func spans(in text: String, known: Set<String>) -> [Span] {
        let source = text as NSString
        let length = source.length
        var spans: [Span] = []
        var index = 0

        func character(_ position: Int) -> unichar { position < length ? source.character(at: position) : 0 }
        func isWordStart(_ c: unichar) -> Bool { (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || c == 95 || c >= 128 }
        func isDigit(_ c: unichar) -> Bool { c >= 48 && c <= 57 }
        func isWordPart(_ c: unichar) -> Bool { isWordStart(c) || isDigit(c) || c == 36 }

        while index < length {
            let c = character(index)
            if c == 45, character(index + 1) == 45 {
                // -- to the end of the line
                var end = index
                while end < length, character(end) != 10, character(end) != 13 { end += 1 }
                spans.append(Span(range: NSRange(location: index, length: end - index), kind: .comment))
                index = end
            } else if c == 47, character(index + 1) == 42 {
                var end = index + 2
                while end < length, !(character(end) == 42 && character(end + 1) == 47) { end += 1 }
                end = min(length, end + 2)
                spans.append(Span(range: NSRange(location: index, length: end - index), kind: .comment))
                index = end
            } else if c == 39 || c == 34 || c == 96 {
                // 'text', "name", `name`; a doubled quote stays inside
                var end = index + 1
                while end < length {
                    if character(end) == c {
                        if character(end + 1) == c { end += 2; continue }
                        end += 1
                        break
                    }
                    end += 1
                }
                let range = NSRange(location: index, length: end - index)
                if c == 39 {
                    spans.append(Span(range: range, kind: .string))
                } else {
                    let name = source.substring(with: NSRange(location: index + 1, length: max(0, end - index - 2)))
                    if known.contains(SQLNames.fold(name)) { spans.append(Span(range: range, kind: .name)) }
                }
                index = end
            } else if isDigit(c) || (c == 46 && isDigit(character(index + 1))) {
                var end = index + 1
                while end < length, isDigit(character(end)) || character(end) == 46 { end += 1 }
                spans.append(Span(range: NSRange(location: index, length: end - index), kind: .number))
                index = end
            } else if isWordStart(c) {
                var end = index + 1
                while end < length, isWordPart(character(end)) { end += 1 }
                let range = NSRange(location: index, length: end - index)
                let word = source.substring(with: range)
                var next = end
                while next < length, character(next) == 32 || character(next) == 9 { next += 1 }
                if known.contains(SQLNames.fold(word)) {
                    spans.append(Span(range: range, kind: .name))
                } else if SQLNames.isKeyword(word), character(next) != 40 || ["in", "exists", "values", "over", "filter", "not", "and", "or", "on", "using", "as", "from", "join", "when", "then", "else", "where", "select"].contains(SQLNames.fold(word)) {
                    spans.append(Span(range: range, kind: .keyword))
                } else if character(next) == 40 {
                    spans.append(Span(range: range, kind: .function))
                }
                index = end
            } else {
                index += 1
            }
        }
        return spans
    }
}
