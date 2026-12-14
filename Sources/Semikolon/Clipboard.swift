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

import AppKit

/// What separates the cells in the text that other programs get when cells are copied.
enum CopyDelimiter: String, CaseIterable {
    case tab, semicolon, comma, document

    private static let key = "CopyDelimiter"

    static var preferred: CopyDelimiter {
        get { CopyDelimiter(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .tab }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: key) }
    }

    func byte(document: UInt8) -> UInt8 {
        switch self {
        case .tab: CSV.tab
        case .semicolon: CSV.semicolon
        case .comma: CSV.comma
        case .document: document
        }
    }
}

enum TableFormat {
    case markdown, html
}

/// A block of cells on the pasteboard: as delimited text for other programs, and exactly as it
/// was for Semikolon itself.
enum Clipboard {
    private static let cellsType = NSPasteboard.PasteboardType("com.stefanradermacher.semikolon.cells")

    static func write(_ block: [[String]], delimiter: UInt8 = CSV.tab, to pasteboard: NSPasteboard = .general) {
        pasteboard.clearContents()
        // A single value goes out as it is; in a block, quotes keep delimiters and line breaks in their cell.
        let text = block.count == 1 && block[0].count == 1 ? block[0][0]
            : CSV.serialize(block, delimiter: delimiter, lineEnding: "\n", endsWithNewline: false)
        pasteboard.setString(text, forType: .string)
        if let data = try? JSONEncoder().encode(block) { pasteboard.setData(data, forType: cellsType) }
    }

    /// The block as a Markdown or HTML table; pasted into Semikolon it is the block again.
    static func write(_ block: [[String]], as format: TableFormat, header: [String]?, rows: [[String]],
                      to pasteboard: NSPasteboard = .general) {
        pasteboard.clearContents()
        switch format {
        case .markdown:
            pasteboard.setString(TableText.markdown(header: header, rows: rows), forType: .string)
        case .html:
            let html = TableText.html(header: header, rows: rows)
            pasteboard.setString("<meta charset=\"utf-8\">" + html, forType: .html)
            pasteboard.setString(html, forType: .string)
        }
        if let data = try? JSONEncoder().encode(block) { pasteboard.setData(data, forType: cellsType) }
    }

    static func read(from pasteboard: NSPasteboard = .general) -> [[String]]? {
        if let data = pasteboard.data(forType: cellsType), let block = try? JSONDecoder().decode([[String]].self, from: data) {
            return block
        }
        let text = pasteboard.string(forType: .string) ?? ""
        if let table = TableText.readMarkdown(text) { return table }
        // Web pages and word processors put the table there as HTML; its text form is often lossy.
        if let table = pasteboard.string(forType: .html).flatMap(TableText.readHTML) { return table }
        if text.hasPrefix("<table"), let table = TableText.readHTML(text) { return table }
        guard !text.isEmpty else { return nil }
        // Text without tabs and line breaks is one value, whatever quotes it has.
        guard text.contains(where: { $0 == "\t" || $0.isNewline }) else { return [[text]] }
        let block = CSV.parse(Array(text.utf8), delimiter: CSV.tab)
        return block.isEmpty ? nil : block
    }

    static var hasContent: Bool {
        NSPasteboard.general.availableType(from: [cellsType, .string, .html]) != nil
    }
}
