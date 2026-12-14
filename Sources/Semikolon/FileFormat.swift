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

/// How a file is made up, apart from its cells.
struct FileFormat: Codable, Equatable {
    /// nil lets the text tell.
    var delimiter: UInt8?
    var encoding: UInt?

    static let delimiters: [UInt8] = [CSV.comma, CSV.semicolon, CSV.tab, CSV.pipe]
    static let encodings: [String.Encoding] = [.utf8, .utf16, .windowsCP1252, .isoLatin1, .macOSRoman]
    static let lineEndings = ["\n", "\r\n", "\r"]

    static func name(ofDelimiter delimiter: UInt8) -> String {
        switch delimiter {
        case CSV.semicolon: String(localized: "Semikolon")
        case CSV.tab: String(localized: "Tabulator")
        case CSV.pipe: String(localized: "senkrechter Strich")
        default: String(localized: "Komma")
        }
    }

    static func name(of encoding: String.Encoding) -> String {
        switch encoding {
        case .utf8: "UTF-8"
        case .utf16: "UTF-16"
        case .windowsCP1252: "Windows-1252"
        case .macOSRoman: "Mac Roman"
        default: "ISO Latin 1"
        }
    }

    static func name(ofLineEnding lineEnding: String) -> String {
        switch lineEnding {
        case "\r\n": "CRLF"
        case "\r": "CR"
        default: "LF"
        }
    }

    /// The text of a file: in the given encoding, else in the one that fits its bytes.
    static func decode(_ data: Data, as chosen: String.Encoding? = nil)
        -> (text: String, encoding: String.Encoding, byteOrderMark: Bool)? {
        let marked = data.starts(with: [0xEF, 0xBB, 0xBF])
        let contents = marked ? data.dropFirst(3) : data
        if let chosen {
            let bytes = chosen == .utf8 ? contents : data
            // Bytes that are not UTF-8 show as replacement marks rather than keeping the file shut.
            let text = chosen == .utf8 ? String(decoding: bytes, as: UTF8.self) : String(data: bytes, encoding: chosen)
            return text.map { ($0, chosen, chosen == .utf8 && marked) }
        }
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]) {
            return String(data: data, encoding: .utf16).map { ($0, .utf16, false) }
        }
        for encoding in [String.Encoding.utf8, .windowsCP1252, .isoLatin1] {
            if let text = String(data: contents, encoding: encoding) { return (text, encoding, marked) }
        }
        return nil
    }
}

/// The menus to read a file again in another way, or to save it in another one. The items carry what
/// they stand for: „d“ delimiter, „e“ encoding, „l“ line ending, „b“ byte order mark.
enum FormatMenu {
    enum Part { case delimiter, encoding, lineEnding }

    static func reread(_ part: Part) -> [NSMenuItem] {
        items(part, action: #selector(TableWindowController.rereadWith(_:)))
    }

    static func save(_ part: Part) -> [NSMenuItem] {
        items(part, action: #selector(TableWindowController.saveWith(_:)))
    }

    private static func items(_ part: Part, action: Selector) -> [NSMenuItem] {
        func item(_ title: String, _ value: String) -> NSMenuItem {
            let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
            item.representedObject = value
            return item
        }
        switch part {
        case .delimiter:
            return FileFormat.delimiters.map { item(FileFormat.name(ofDelimiter: $0), "d\($0)") }
        case .encoding:
            var items = FileFormat.encodings.map { item(FileFormat.name(of: $0), "e\($0.rawValue)") }
            if action == #selector(TableWindowController.saveWith(_:)) { items.insert(item("UTF-8 BOM", "b"), at: 1) }
            return items
        case .lineEnding:
            return FileFormat.lineEndings.map { item(FileFormat.name(ofLineEnding: $0), "l" + $0) }
        }
    }

    /// What a click on a part of the status line opens.
    static func popUp(_ part: Part) -> NSMenu {
        let menu = NSMenu()
        if part != .lineEnding {
            menu.addItem(.sectionHeader(title: String(localized: "Neu einlesen mit")))
            reread(part).forEach(menu.addItem)
            menu.addItem(.separator())
        }
        menu.addItem(.sectionHeader(title: String(localized: "Sichern mit")))
        save(part).forEach(menu.addItem)
        return menu
    }
}
