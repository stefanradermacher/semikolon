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

/// What is searched for in the cells.
struct SearchQuery {
    private let expression: NSRegularExpression
    private let isRegex: Bool

    /// Nil if there is nothing to search for or the regular expression is not finished.
    init?(_ text: String, caseSensitive: Bool, wholeCell: Bool, isRegex: Bool) {
        guard !text.isEmpty else { return nil }
        var pattern = isRegex ? text : NSRegularExpression.escapedPattern(for: text)
        if wholeCell { pattern = "\\A(?:\(pattern))\\z" }
        guard let expression = try? NSRegularExpression(pattern: pattern, options: caseSensitive ? [] : .caseInsensitive) else {
            return nil
        }
        self.expression = expression
        self.isRegex = isRegex
    }

    private func range(of value: String) -> NSRange { NSRange(location: 0, length: value.utf16.count) }

    func matches(_ value: String) -> Bool {
        expression.firstMatch(in: value, range: range(of: value)) != nil
    }

    /// The value with every match replaced; with a regular expression, $1 stands for the first group.
    func replacing(in value: String, with replacement: String) -> String {
        let template = isRegex ? replacement : NSRegularExpression.escapedTemplate(for: replacement)
        return expression.stringByReplacingMatches(in: value, range: range(of: value), withTemplate: template)
    }
}
