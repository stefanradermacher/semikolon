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

/// The sheet for splitting or joining columns: a separator, and below it what comes of it for the
/// first rows.
final class ColumnDialog: NSObject, NSTextFieldDelegate {
    private let alert = NSAlert()
    private let field = NSTextField(string: "")
    private let preview = NSTextField(wrappingLabelWithString: "")
    private let example: (String) -> [String]

    /// `example` gives the preview lines for a separator.
    private init(title: String, button: String, separator: String, example: @escaping (String) -> [String]) {
        self.example = example
        super.init()
        alert.messageText = title
        alert.informativeText = String(localized: "Auch Leerzeichen gehören zum Trennzeichen.")
        alert.addButton(withTitle: button)
        alert.addButton(withTitle: String(localized: "Abbrechen"))

        field.stringValue = separator
        field.delegate = self
        preview.font = .monospacedSystemFont(ofSize: 11, weight: .regular)
        preview.textColor = .secondaryLabelColor
        preview.maximumNumberOfLines = 4
        preview.cell?.truncatesLastVisibleLine = true

        let label = NSTextField(labelWithString: String(localized: "Trennzeichen:"))
        label.frame = NSRect(x: 0, y: 70, width: 100, height: 17)
        field.frame = NSRect(x: 105, y: 67, width: 215, height: 22)
        preview.frame = NSRect(x: 0, y: 0, width: 320, height: 58)
        let view = NSView(frame: NSRect(x: 0, y: 0, width: 320, height: 90))
        view.subviews = [label, field, preview]
        alert.accessoryView = view
        alert.window.initialFirstResponder = field
        update()
    }

    private func update() {
        let separator = field.stringValue
        preview.stringValue = separator.isEmpty && !allowsEmpty ? "" : example(separator).joined(separator: "\n")
        alert.buttons.first?.isEnabled = !separator.isEmpty || allowsEmpty
    }

    /// Joining without anything in between is fine; splitting is not.
    private var allowsEmpty = false

    func controlTextDidChange(_ notification: Notification) { update() }

    private func run(in window: NSWindow, then action: @escaping (String) -> Void) {
        // The completion handler keeps the dialog alive while the sheet is open.
        alert.beginSheetModal(for: window) { response in
            if response == .alertFirstButtonReturn { action(self.field.stringValue) }
        }
    }

    static func split(column values: [String], in window: NSWindow, then action: @escaping (String) -> Void) {
        // The most frequent of the usual separators in the first values.
        let usual = [", ", "; ", " ", ";", ",", "/", "-", "|"]
        let separator = usual.max { first, second in
            values.filter { $0.contains(first) }.count < values.filter { $0.contains(second) }.count
        }.flatMap { found in values.contains { $0.contains(found) } ? found : nil } ?? " "
        ColumnDialog(title: String(localized: "Spalte teilen"), button: String(localized: "Teilen"), separator: separator) { separator in
            values.prefix(4).map { CSVDocument.split($0, by: separator).joined(separator: "  │  ") }
        }.run(in: window, then: action)
    }

    static func join(rows: [[String]], in window: NSWindow, then action: @escaping (String) -> Void) {
        let dialog = ColumnDialog(title: String(localized: "Spalten verbinden"), button: String(localized: "Verbinden"), separator: " ") { separator in
            rows.prefix(4).map { CSVDocument.join($0, with: separator) }
        }
        dialog.allowsEmpty = true
        dialog.run(in: window, then: action)
    }
}
