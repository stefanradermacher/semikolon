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

/// Tables as Markdown and HTML, written for the pasteboard and recognised on it.
enum TableText {
    // MARK: Writing

    /// Markdown needs a header line; without one it stays empty.
    static func markdown(header: [String]?, rows: [[String]]) -> String {
        let width = max(header?.count ?? 0, rows.map(\.count).max() ?? 0)
        func line(_ cells: [String]) -> String {
            let padded = cells + Array(repeating: "", count: width - cells.count)
            return "| " + padded.map {
                $0.replacingOccurrences(of: "|", with: "\\|").split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
                    .joined(separator: "<br>")
            }.joined(separator: " | ") + " |"
        }
        let separator = "|" + String(repeating: " --- |", count: width)
        return ([line(header ?? []), separator] + rows.map(line)).joined(separator: "\n")
    }

    static func html(header: [String]?, rows: [[String]]) -> String {
        func escaped(_ text: String) -> String {
            text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;")
                .split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).joined(separator: "<br>")
        }
        func line(_ cells: [String], _ tag: String) -> String {
            "<tr>" + cells.map { "<\(tag)>\(escaped($0))</\(tag)>" }.joined() + "</tr>"
        }
        var lines = ["<table>"]
        if let header { lines.append("<thead>" + line(header, "th") + "</thead>") }
        lines += ["<tbody>"] + rows.map { line($0, "td") } + ["</tbody>", "</table>"]
        return lines.joined(separator: "\n")
    }

    // MARK: Reading

    /// The cells of a Markdown table, if the text is one.
    static func readMarkdown(_ text: String) -> [[String]]? {
        let lines = text.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }
        guard lines.count >= 2, lines[0].contains("|"), lines[1].contains("-"), lines[1].contains("|"),
              lines[1].allSatisfy({ "|-: \t".contains($0) }) else { return nil }
        func cells(_ line: String) -> [String] {
            var parts: [String] = [""]
            var escaped = false
            for character in line {
                if escaped {
                    parts[parts.count - 1] += character == "|" ? "|" : "\\\(character)"
                    escaped = false
                } else if character == "\\" {
                    escaped = true
                } else if character == "|" {
                    parts.append("")
                } else {
                    parts[parts.count - 1].append(character)
                }
            }
            if escaped { parts[parts.count - 1] += "\\" }
            // The pipes at both ends are decoration.
            if line.hasPrefix("|") { parts.removeFirst() }
            if line.hasSuffix("|"), !line.hasSuffix("\\|"), !parts.isEmpty { parts.removeLast() }
            return parts.map {
                $0.trimmingCharacters(in: .whitespaces)
                    .replacingOccurrences(of: "<br\\s*/?>", with: "\n", options: [.regularExpression, .caseInsensitive])
            }
        }
        var rows = lines.enumerated().filter { $0.offset != 1 }.map { cells($0.element) }
        if rows.first?.allSatisfy(\.isEmpty) == true { rows.removeFirst() }
        return rows.isEmpty ? nil : rows
    }

    /// The cells of the first table in the HTML, if it has more than one cell.
    static func readHTML(_ html: String) -> [[String]]? {
        guard html.range(of: "<table", options: .caseInsensitive) != nil else { return nil }
        let marked = html.replacingOccurrences(of: "<br[^>]*>", with: "\u{2063}", options: [.regularExpression, .caseInsensitive])
        guard let document = try? XMLDocument(xmlString: marked, options: [.documentTidyHTML, .nodeLoadExternalEntitiesNever]),
              let table = try? document.nodes(forXPath: "//*[local-name()='table']").first,
              let lines = try? table.nodes(forXPath: ".//*[local-name()='tr']") else { return nil }
        let rows = lines.map { line -> [String] in
            (line.children ?? []).compactMap { $0 as? XMLElement }
                .filter { ["td", "th"].contains($0.localName?.lowercased()) }
                .flatMap { cell -> [String] in
                    let text = (cell.stringValue ?? "").split(whereSeparator: \.isWhitespace).joined(separator: " ")
                        .replacingOccurrences(of: " ?\u{2063} ?", with: "\n", options: .regularExpression)
                    // A cell over several columns leaves the others empty.
                    let span = min(max(cell.attribute(forName: "colspan")?.stringValue.flatMap(Int.init) ?? 1, 1), 1000)
                    return [text] + Array(repeating: "", count: span - 1)
                }
        }.filter { !$0.isEmpty }
        return rows.reduce(0) { $0 + $1.count } > 1 ? rows : nil
    }
}
