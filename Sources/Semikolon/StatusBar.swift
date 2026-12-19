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
    private let figures = StatusBar.label()
    /// Counts the calculations of the figures of the selection, so that only the latest one is shown.
    private var figuresRun = 0
    private let delimiter = StatusBar.button()
    private let encoding = StatusBar.button()
    private let lineEnding = StatusBar.button()
    private let sql = NSButton(title: "", target: nil, action: #selector(TableWindowController.toggleSQLSidebar(_:)))

    private let lock = NSImageView()

    /// Whether the table is locked against changes; a lock then shows beside the format.
    var readOnly = false {
        didSet { lock.isHidden = !readOnly }
    }

    /// Whether the SQL sidebar is open; the symbol is then colored.
    var sqlShown = false {
        didSet { sql.contentTintColor = sqlShown ? .controlAccentColor : .secondaryLabelColor }
    }

    private static func button() -> NSButton {
        let button = NSButton(title: "", target: nil, action: nil)
        button.isBordered = false
        button.font = .systemFont(ofSize: 11)
        return button
    }

    private static func label() -> NSTextField {
        let label = NSTextField(labelWithString: "")
        label.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular)
        label.textColor = .secondaryLabelColor
        return label
    }

    init() {
        super.init(frame: .zero)
        let left = NSStackView(views: [size, selected, length, figures])
        sql.image = NSImage(systemSymbolName: "cylinder.split.1x2", accessibilityDescription: String(localized: "SQL-Seitenleiste"))
        sql.imageScaling = .scaleProportionallyDown
        sql.isBordered = false
        sql.contentTintColor = .secondaryLabelColor
        sql.toolTip = String(localized: "SQL-Seitenleiste ein- oder ausblenden (⌥⌘S)")
        lock.image = NSImage(systemSymbolName: "lock.fill", accessibilityDescription: String(localized: "Nur lesen"))
        lock.contentTintColor = .secondaryLabelColor
        lock.toolTip = String(localized: "Die Tabelle ist auf „Nur lesen“ gestellt (Ablage → Nur lesen).")
        lock.isHidden = true
        let right = NSStackView(views: [lock, delimiter, encoding, lineEnding, sql])
        for button in [delimiter, encoding, lineEnding] {
            button.target = self
            button.action = #selector(choose(_:))
        }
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

    @objc private func choose(_ sender: NSButton) {
        let part: FormatMenu.Part = sender === delimiter ? .delimiter : sender === encoding ? .encoding : .lineEnding
        FormatMenu.popUp(part).popUp(positioning: nil, at: NSPoint(x: 0, y: -4), in: sender)
    }

    private func show(_ text: String, on button: NSButton) {
        button.attributedTitle = NSAttributedString(string: text, attributes: [
            .font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor,
        ])
    }

    /// Sum, mean, and median of the numbers among the selected cells, worked out off the main thread.
    private func updateFigures(sheet: SheetView, cells: Int) {
        figuresRun += 1
        figures.stringValue = ""
        figures.isHidden = true
        guard cells > 1, cells <= 2_000_000 else { return }
        let block = sheet.selectionBlock()
        let run = figuresRun
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let texts = block.joined().filter { !$0.isEmpty }
            let comma = CellValue.usesDecimalComma(texts.prefix(1000))
            let numbers = texts.compactMap { CellValue.number($0, decimalComma: comma) }
            guard numbers.count > 1, let statistics = NumberStatistics(numbers) else { return }
            let style = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...4))
            let text = String(localized: "Summe: \(statistics.sum.formatted(style))  Mittelwert: \(statistics.mean.formatted(style))  Median: \(statistics.median.formatted(style))")
            DispatchQueue.main.async {
                guard let self, self.figuresRun == run else { return }
                self.figures.stringValue = text
                self.figures.isHidden = false
            }
        }
    }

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
        updateFigures(sheet: sheet, cells: cells)
        show(String(localized: "Trennzeichen: \(document.delimiterName)"), on: delimiter)
        show(document.encodingName, on: encoding)
        show(document.lineEndingName, on: lineEnding)
        readOnly = document.isReadOnly
    }
}
