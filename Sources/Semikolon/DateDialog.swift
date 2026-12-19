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

/// The choices for turning dates into another format, with a preview of what the selected cells become.
final class DateConvertOptions: NSObject, NSTextFieldDelegate {
    let view: NSView
    private let reading = NSPopUpButton(frame: .zero, pullsDown: false)
    private let writing = NSPopUpButton(frame: .zero, pullsDown: false)
    private let custom = NSTextField(string: "dd.MM.yyyy")
    private let keepTime = NSButton(checkboxWithTitle: String(localized: "Uhrzeit behalten, wenn es eine gibt"), target: nil, action: nil)
    private let preview = NSTextField(wrappingLabelWithString: "")
    private let samples: [String]
    /// Told when the choices change, to enable or disable the button of the dialog.
    var onChange: ((Bool) -> Void)?

    var order: DateConversion.Order { DateConversion.Order(rawValue: reading.indexOfSelectedItem) ?? .automatic }
    private var preset: DateConversion.Preset? { DateConversion.Preset(rawValue: writing.indexOfSelectedItem) }
    var pattern: String { preset?.pattern ?? custom.stringValue }
    var keepsTime: Bool { keepTime.state == .on }
    var presetUsed: DateConversion.Preset? { preset }

    /// `samples` are the filled selected cells, or a part of them for the preview.
    init(samples: [String]) {
        self.samples = samples
        let grid = NSGridView(views: [
            [NSTextField(labelWithString: String(localized: "Lesen als:")), reading],
            [NSTextField(labelWithString: String(localized: "Schreiben als:")), writing],
            [NSGridCell.emptyContentView, custom],
            [NSGridCell.emptyContentView, keepTime],
            [NSTextField(labelWithString: String(localized: "Vorschau:")), preview],
        ])
        grid.rowAlignment = .firstBaseline
        grid.column(at: 0).xPlacement = .trailing
        grid.rowSpacing = 8
        grid.frame = NSRect(x: 0, y: 0, width: 440, height: 225)
        view = grid
        super.init()
        for title in [String(localized: "Automatisch (31.12.2026, 2026-12-31, 12/31/2026)"),
                      String(localized: "Tag vor Monat (auch 31/12/2026)"), String(localized: "Monat vor Tag (auch 12.31.2026)")] {
            reading.addItem(withTitle: title)
        }
        for preset in DateConversion.Preset.allCases { writing.addItem(withTitle: "\(preset.title): \(preset.example)") }
        writing.addItem(withTitle: String(localized: "Eigenes Muster:"))
        custom.placeholderString = "dd.MM.yyyy"
        custom.delegate = self
        keepTime.state = .on
        preview.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
        preview.textColor = .secondaryLabelColor
        preview.maximumNumberOfLines = 7
        preview.preferredMaxLayoutWidth = 300
        for control in [reading, writing] as [NSPopUpButton] {
            control.target = self
            control.action = #selector(changed)
            control.widthAnchor.constraint(lessThanOrEqualToConstant: 300).isActive = true
        }
        keepTime.target = self
        keepTime.action = #selector(changed)
        custom.widthAnchor.constraint(equalToConstant: 200).isActive = true
        update()
    }

    @objc private func changed() { update() }

    func controlTextDidChange(_ notification: Notification) {
        // Typing in the field means this pattern.
        writing.selectItem(at: DateConversion.Preset.allCases.count)
        update()
    }

    private func update() {
        let isCustom = preset == nil
        custom.isEnabled = isCustom
        keepTime.isEnabled = !isCustom
        let pattern = pattern
        var lines: [String] = []
        var readable = 0
        var unread: String?
        for text in samples where !text.isEmpty {
            if let result = DateConversion.convert(text, order: order, pattern: pattern, keepTime: keepsTime, preset: preset) {
                readable += 1
                if lines.count < 4, !lines.contains(where: { $0.hasPrefix(text + " ") }) { lines.append("\(text) → \(result)") }
            } else if unread == nil {
                unread = text
            }
        }
        let filled = samples.filter { !$0.isEmpty }.count
        var text = lines.joined(separator: "\n")
        if filled == 0 {
            text = String(localized: "Keine Werte ausgewählt.")
        } else if readable == 0 {
            text = String(localized: "Kein Wert lässt sich als Datum lesen.")
        } else {
            text += "\n" + String(localized: "\(readable) von \(filled) Werten lesbar")
            if let unread { text += "\n" + String(localized: "bleibt unverändert, zum Beispiel: \(unread)") }
        }
        preview.stringValue = text
        onChange?(readable > 0 && !pattern.isEmpty)
    }
}

extension TableWindowController {
    /// Writes the dates of the selected cells in another format, in one step that can be undone.
    @objc func convertDates(_ sender: Any?) {
        guard let window, let sheet, let document = csvDocument else { return }
        sheet.commitEditing()
        let records = sheet.selectionRecords.filter { $0 >= sheet.headerOffset }
        let columns = Array(sheet.selectionColumns)
        let rows = records.map { record in columns.map { document.cell(row: record, column: $0) } }
        let filled = rows.joined().filter { !$0.isEmpty }
        let options = DateConvertOptions(samples: Array(filled.prefix(3000)))
        let alert = NSAlert()
        alert.messageText = String(localized: "Datumsformat umwandeln")
        alert.informativeText = String(localized: "Umgewandelt werden die Datumswerte der ausgewählten Zellen. Alles andere bleibt, wie es ist.")
        alert.accessoryView = options.view
        let convert = alert.addButton(withTitle: String(localized: "Umwandeln"))
        alert.addButton(withTitle: String(localized: "Abbrechen"))
        options.onChange = { convert.isEnabled = $0 }
        alert.beginSheetModal(for: window) { [weak self] response in
            guard response == .alertFirstButtonReturn, let self, let document = self.csvDocument else { return }
            var known: [String: String?] = [:]
            let block = rows.map { row in
                row.map { text -> String in
                    if text.isEmpty { return text }
                    if let cached = known[text] { return cached ?? text }
                    let result = DateConversion.convert(text, order: options.order, pattern: options.pattern,
                                                        keepTime: options.keepsTime, preset: options.presetUsed)
                    known[text] = .some(result)
                    return result ?? text
                }
            }
            document.paste(block, records: records, columns: columns, actionName: String(localized: "Datumsformat umwandeln"))
        }
    }
}
