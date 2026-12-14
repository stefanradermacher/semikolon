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

/// The line below the grid: size and selection on the left, the file's format on the right.
final class StatusBar: NSView {
    static let height: CGFloat = 24
    private let size = StatusBar.label()
    private let selected = StatusBar.label()
    private let length = StatusBar.label()
    private let delimiter = StatusBar.label()
    private let encoding = StatusBar.label()
    private let lineEnding = StatusBar.label()

    private static func label() -> NSTextField {
        let label = NSTextField(labelWithString: "")
        label.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        label.textColor = .secondaryLabelColor
        return label
    }

    init() {
        super.init(frame: .zero)
        let left = NSStackView(views: [size, selected, length])
        let right = NSStackView(views: [delimiter, encoding, lineEnding])
        let line = NSBox()
        line.boxType = .separator
        left.spacing = 24
        right.spacing = 24
        for view in [left, right, line] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            line.topAnchor.constraint(equalTo: topAnchor),
            line.leadingAnchor.constraint(equalTo: leadingAnchor),
            line.trailingAnchor.constraint(equalTo: trailingAnchor),
            left.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            left.centerYAnchor.constraint(equalTo: centerYAnchor),
            right.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            right.centerYAnchor.constraint(equalTo: centerYAnchor),
        ])
        left.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func update(document: CSVDocument, sheet: SheetView) {
        let rows = document.rows.count, columns = document.columnCount
        let shown = sheet.dataRows, total = sheet.totalRows
        size.stringValue = sheet.isFiltered ? String(localized: "\(shown) von \(total) Zeilen × \(columns) Spalten")
            : String(localized: "\(rows) Zeilen × \(columns) Spalten")
        if !sheet.hiddenColumns.isEmpty {
            let hidden = sheet.hiddenColumns.count
            size.stringValue += " " + String(localized: "(\(hidden) ausgeblendet)")
        }
        let cells = max(1, sheet.selectedCellCount)
        selected.stringValue = cells == 1 ? String(localized: "Ausgewählt: 1 Zelle") : String(localized: "Ausgewählt: \(cells) Zellen")
        let count = sheet.text(at: sheet.selection.anchor).count
        length.stringValue = String(localized: "Zellenlänge: \(count)")
        length.isHidden = cells != 1
        delimiter.stringValue = String(localized: "Trennzeichen: \(document.delimiterName)")
        encoding.stringValue = document.encodingName
        lineEnding.stringValue = document.lineEndingName
    }
}
