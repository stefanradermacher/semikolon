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

/// The popover of a column: sorting, figures, and its values to filter by.
final class ColumnToolsController: NSViewController, NSTableViewDataSource, NSTableViewDelegate, NSSearchFieldDelegate {
    static let emptyTitle = String(localized: "(leer)")

    var sort: ((_ ascending: Bool) -> Void)?
    /// The values ticked; nil if all of them are, which means no filter.
    var filter: ((values: [String], excluded: Bool)?) -> Void = { _ in }

    private let name: String
    private let cells: [String]
    /// What is ticked at the start: a filter already set on the column.
    private let current: (values: [String], excluded: Bool)?

    private var summary: ColumnSummary?
    private var unticked = Set<String>()
    private var shown: [Int] = []

    private let figures = NSGridView()
    private let search = NSSearchField()
    private let table = NSTableView()
    private let apply = NSButton(title: String(localized: "Filtern"), target: nil, action: nil)
    private let spinner = NSProgressIndicator()

    init(name: String, cells: [String], current: (values: [String], excluded: Bool)?) {
        self.name = name
        self.cells = cells
        self.current = current
        super.init(nibName: nil, bundle: nil)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func loadView() {
        let title = NSTextField(labelWithString: name)
        title.font = .boldSystemFont(ofSize: NSFont.systemFontSize)
        title.lineBreakMode = .byTruncatingTail
        let ascending = NSButton(title: String(localized: "Aufsteigend"), target: self, action: #selector(sortAscending))
        let descending = NSButton(title: String(localized: "Absteigend"), target: self, action: #selector(sortDescending))
        ascending.image = NSImage(systemSymbolName: "arrow.up", accessibilityDescription: nil)
        descending.image = NSImage(systemSymbolName: "arrow.down", accessibilityDescription: nil)
        for button in [ascending, descending] { button.imagePosition = .imageLeading }

        search.placeholderString = String(localized: "Werte suchen")
        search.delegate = self

        let value = NSTableColumn(identifier: .init("value"))
        value.width = 200
        let count = NSTableColumn(identifier: .init("count"))
        count.width = 60
        table.addTableColumn(value)
        table.addTableColumn(count)
        table.headerView = nil
        table.rowHeight = 20
        table.dataSource = self
        table.delegate = self
        table.selectionHighlightStyle = .none
        let scroll = NSScrollView()
        scroll.documentView = table
        scroll.hasVerticalScroller = true
        scroll.borderType = .bezelBorder

        let all = NSButton(title: String(localized: "Alle"), target: self, action: #selector(tickAll))
        let none = NSButton(title: String(localized: "Keine"), target: self, action: #selector(tickNone))
        apply.target = self
        apply.action = #selector(applyFilter)
        apply.keyEquivalent = "\r"
        apply.isEnabled = false
        for button in [ascending, descending, all, none, apply] { button.controlSize = .small }
        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isDisplayedWhenStopped = false

        func line() -> NSBox {
            let box = NSBox()
            box.boxType = .separator
            return box
        }
        let buttons = NSStackView(views: [all, none, NSView(), apply])
        let stack = NSStackView(views: [title, NSStackView(views: [ascending, descending]), line(), spinner, figures, line(),
                                        search, scroll, buttons])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 8
        stack.edgeInsets = NSEdgeInsets(top: 12, left: 12, bottom: 12, right: 12)
        stack.translatesAutoresizingMaskIntoConstraints = false
        let content = NSView()
        content.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: content.topAnchor),
            stack.bottomAnchor.constraint(equalTo: content.bottomAnchor),
            stack.leadingAnchor.constraint(equalTo: content.leadingAnchor),
            stack.trailingAnchor.constraint(equalTo: content.trailingAnchor),
            content.widthAnchor.constraint(equalToConstant: 320),
            scroll.heightAnchor.constraint(equalToConstant: 220),
            scroll.widthAnchor.constraint(equalToConstant: 296),
            search.widthAnchor.constraint(equalToConstant: 296),
            buttons.widthAnchor.constraint(equalToConstant: 296),
            title.widthAnchor.constraint(lessThanOrEqualToConstant: 296),
        ])
        view = content
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        spinner.startAnimation(nil)
        let cells = cells
        // A large column takes a moment to count.
        DispatchQueue.global(qos: .userInitiated).async {
            let summary = ColumnSummary(cells)
            DispatchQueue.main.async { [weak self] in self?.show(summary) }
        }
    }

    private func show(_ summary: ColumnSummary) {
        self.summary = summary
        spinner.stopAnimation(nil)
        // Gone, it takes no room in the stack.
        spinner.isHidden = true
        if let current {
            let picked = Set(current.values)
            unticked = current.excluded ? picked : Set(summary.values.map(\.value)).subtracting(picked)
        }
        func row(_ label: String, _ value: String) {
            let caption = NSTextField(labelWithString: label)
            caption.textColor = .secondaryLabelColor
            let field = NSTextField(labelWithString: value)
            field.lineBreakMode = .byTruncatingTail
            field.widthAnchor.constraint(lessThanOrEqualToConstant: 180).isActive = true
            for text in [caption, field] { text.font = .systemFont(ofSize: NSFont.smallSystemFontSize) }
            figures.addRow(with: [caption, field])
        }
        row(String(localized: "Anzahl:"), summary.total.formatted())
        row(String(localized: "Leer:"), summary.empty.formatted())
        row(String(localized: "Verschieden:"), summary.distinct.formatted())
        if let minimum = summary.minimum, let maximum = summary.maximum {
            row(String(localized: "Minimum:"), minimum)
            row(String(localized: "Maximum:"), maximum)
        }
        if let sum = summary.sum, let mean = summary.mean {
            let style = FloatingPointFormatStyle<Double>.number.precision(.fractionLength(0...4))
            row(String(localized: "Summe:"), sum.formatted(style))
            row(String(localized: "Mittelwert:"), mean.formatted(style))
            if let statistics = summary.statistics {
                row(String(localized: "Median:"), statistics.median.formatted(style))
                row(String(localized: "Quartile:"), "\(statistics.firstQuartile.formatted(style)) · \(statistics.thirdQuartile.formatted(style))")
                if let deviation = statistics.standardDeviation, let variance = statistics.variance {
                    row(String(localized: "Standardabweichung:"), deviation.formatted(style))
                    row(String(localized: "Varianz:"), variance.formatted(style))
                }
            }
        }
        if let mode = summary.mode {
            row(String(localized: "Häufigster Wert:"), "\(mode.value) (\(mode.count.formatted())×)")
        }
        figures.column(at: 0).xPlacement = .trailing
        figures.rowSpacing = 3
        list()
        apply.isEnabled = true
    }

    private func list() {
        guard let summary else { return }
        let text = search.stringValue
        shown = summary.values.indices.filter {
            text.isEmpty || summary.values[$0].value.range(of: text, options: .caseInsensitive) != nil
        }
        table.reloadData()
    }

    func controlTextDidChange(_ notification: Notification) { list() }

    func numberOfRows(in tableView: NSTableView) -> Int { shown.count }

    func tableView(_ tableView: NSTableView, viewFor column: NSTableColumn?, row: Int) -> NSView? {
        guard let entry = summary?.values[shown[row]] else { return nil }
        if column?.identifier.rawValue == "count" {
            let field = NSTextField(labelWithString: entry.count.formatted())
            field.alignment = .right
            field.textColor = .secondaryLabelColor
            field.font = .monospacedDigitSystemFont(ofSize: NSFont.smallSystemFontSize, weight: .regular)
            return field
        }
        let title = entry.value.isEmpty ? Self.emptyTitle : entry.value.split(whereSeparator: \.isNewline).joined(separator: " ⏎ ")
        let box = NSButton(checkboxWithTitle: title, target: self, action: #selector(tick(_:)))
        box.controlSize = .small
        box.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        box.lineBreakMode = .byTruncatingTail
        box.state = unticked.contains(entry.value) ? .off : .on
        return box
    }

    @objc private func tick(_ sender: NSButton) {
        let row = table.row(for: sender)
        guard row >= 0, let value = summary?.values[shown[row]].value else { return }
        if sender.state == .on { unticked.remove(value) } else { unticked.insert(value) }
    }

    /// „Alle“ and „Keine“ act on what the search shows.
    @objc private func tickAll() {
        for index in shown { if let value = summary?.values[index].value { unticked.remove(value) } }
        table.reloadData()
    }

    @objc private func tickNone() {
        for index in shown { if let value = summary?.values[index].value { unticked.insert(value) } }
        table.reloadData()
    }

    @objc private func applyFilter() {
        guard let summary else { return }
        let all = summary.values.map(\.value)
        let ticked = all.filter { !unticked.contains($0) }
        guard !ticked.isEmpty else { return NSSound.beep() }
        let excluded = all.filter(unticked.contains)
        // The shorter list says the same.
        if excluded.isEmpty {
            filter(nil)
        } else if ticked.count <= excluded.count {
            filter((ticked, false))
        } else {
            filter((excluded, true))
        }
        dismissPopover()
    }

    @objc private func sortAscending() {
        dismissPopover()
        sort?(true)
    }

    @objc private func sortDescending() {
        dismissPopover()
        sort?(false)
    }

    private func dismissPopover() { view.window?.performClose(nil) }
}
