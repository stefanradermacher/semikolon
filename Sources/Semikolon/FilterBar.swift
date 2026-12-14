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

/// The bar above the grid with the conditions of the filter, one line each.
final class FilterBar: NSView, NSTextFieldDelegate, TopBar {
    private let match = NSPopUpButton(frame: .zero, pullsDown: false)
    private let caseSensitive = NSButton(checkboxWithTitle: String(localized: "Groß/klein"), target: nil, action: nil)
    private let lines = NSStackView()
    private var conditionLines: [ConditionLine] = []
    private var pending: DispatchWorkItem?

    /// The names of the table's columns, for the pop-up buttons.
    var columnTitles: () -> [String] = { [] }
    var filterChanged: (() -> Void)?
    var close: (() -> Void)?
    var heightChanged: (() -> Void)?

    var height: CGFloat { 36 + 26 * CGFloat(conditionLines.count) }

    var filter: RowFilter {
        RowFilter(conditions: conditionLines.map(\.condition), matchesAll: match.indexOfSelectedItem == 0,
                  caseSensitive: caseSensitive.state == .on)
    }

    init() {
        super.init(frame: .zero)
        match.addItems(withTitles: [String(localized: "alle Bedingungen erfüllen"), String(localized: "eine Bedingung erfüllen")])
        for control in [match, caseSensitive] as [NSControl] {
            control.controlSize = .small
            control.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
            control.target = self
            control.action = #selector(changed)
        }
        let intro = NSTextField(labelWithString: String(localized: "Zeilen zeigen, die"))
        intro.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        let add = NSButton(title: String(localized: "Bedingung hinzufügen"), target: self, action: #selector(addLine))
        let done = NSButton(title: String(localized: "Filter beenden"), target: self, action: #selector(finish))
        for button in [add, done] {
            button.controlSize = .small
            button.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        }
        let top = NSStackView(views: [intro, match, caseSensitive, NSView(), add, done])
        lines.orientation = .vertical
        lines.alignment = .leading
        lines.spacing = 4
        let all = NSStackView(views: [top, lines])
        all.orientation = .vertical
        all.alignment = .leading
        all.spacing = 6
        let line = NSBox()
        line.boxType = .separator
        for view in [all, line] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            all.topAnchor.constraint(equalTo: topAnchor, constant: 7),
            all.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            all.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            top.widthAnchor.constraint(equalTo: all.widthAnchor),
            line.bottomAnchor.constraint(equalTo: bottomAnchor),
            line.leadingAnchor.constraint(equalTo: leadingAnchor),
            line.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    var isEmpty: Bool { conditionLines.isEmpty }

    /// A further line for a column; returns the field to type into.
    @discardableResult
    func add(column: Int) -> NSTextField {
        let line = ConditionLine(titles: columnTitles(), condition: FilterCondition(column: column), bar: self)
        conditionLines.append(line)
        lines.addArrangedSubview(line.view)
        heightChanged?()
        changed()
        return line.value
    }

    fileprivate func remove(_ line: ConditionLine) {
        conditionLines.removeAll { $0 === line }
        line.view.removeFromSuperview()
        if conditionLines.isEmpty {
            finish()
        } else {
            heightChanged?()
            changed()
        }
    }

    func clear() {
        for line in conditionLines { line.view.removeFromSuperview() }
        conditionLines = []
    }

    /// After columns came, went or moved: the conditions follow their columns.
    func columnsChanged(_ change: CSVDocument.IndexChange) {
        let titles = columnTitles()
        for line in conditionLines {
            if let column = change.position(of: line.condition.column) {
                line.setColumns(titles, selected: column)
            } else {
                remove(line)
            }
        }
    }

    @objc private func addLine() {
        window?.makeFirstResponder(add(column: conditionLines.last?.condition.column ?? 0))
    }

    @objc fileprivate func changed() {
        pending?.cancel()
        filterChanged?()
    }

    @objc private func finish() { close?() }

    /// While typing, the table is filtered after a short pause.
    func controlTextDidChange(_ notification: Notification) {
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.filterChanged?() }
        pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.25, execute: work)
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(insertNewline(_:)): changed()
        case #selector(cancelOperation(_:)): finish()
        default: return false
        }
        return true
    }
}

/// Column, comparison and value of one condition.
private final class ConditionLine: NSObject {
    let view = NSStackView()
    let value = NSTextField(string: "")
    private let upper = NSTextField(string: "")
    private let and = NSTextField(labelWithString: String(localized: "und"))
    private let columns = NSPopUpButton(frame: .zero, pullsDown: false)
    private let comparisons = NSPopUpButton(frame: .zero, pullsDown: false)
    private unowned let bar: FilterBar

    var condition: FilterCondition {
        FilterCondition(column: max(columns.indexOfSelectedItem, 0),
                        comparison: FilterCondition.Operator.allCases[max(comparisons.indexOfSelectedItem, 0)],
                        value: value.stringValue, upper: upper.stringValue)
    }

    init(titles: [String], condition: FilterCondition, bar: FilterBar) {
        self.bar = bar
        super.init()
        setColumns(titles, selected: condition.column)
        comparisons.addItems(withTitles: FilterCondition.Operator.allCases.map(\.title))
        comparisons.selectItem(at: FilterCondition.Operator.allCases.firstIndex(of: condition.comparison) ?? 0)
        and.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        let remove = NSButton(image: NSImage(systemSymbolName: "minus.circle", accessibilityDescription: String(localized: "Bedingung entfernen"))!,
                              target: self, action: #selector(removeLine))
        remove.isBordered = false
        for control in [columns, comparisons, value, upper] as [NSControl] {
            control.controlSize = .small
            control.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        }
        columns.widthAnchor.constraint(equalToConstant: 180).isActive = true
        comparisons.widthAnchor.constraint(equalToConstant: 170).isActive = true
        value.widthAnchor.constraint(equalToConstant: 200).isActive = true
        upper.widthAnchor.constraint(equalToConstant: 120).isActive = true
        value.delegate = bar
        upper.delegate = bar
        columns.target = bar
        columns.action = #selector(FilterBar.changed)
        comparisons.target = self
        comparisons.action = #selector(comparisonChanged)
        view.setViews([columns, comparisons, value, and, upper, remove], in: .leading)
        view.spacing = 6
        showFields()
    }

    func setColumns(_ titles: [String], selected: Int) {
        columns.removeAllItems()
        // Not addItems: columns may have the same name.
        for title in titles { columns.menu?.addItem(NSMenuItem(title: title, action: nil, keyEquivalent: "")) }
        columns.selectItem(at: min(selected, titles.count - 1))
    }

    private func showFields() {
        let comparison = condition.comparison
        value.isHidden = !comparison.needsValue
        and.isHidden = comparison != .between
        upper.isHidden = comparison != .between
    }

    @objc private func comparisonChanged() {
        showFields()
        bar.changed()
    }

    @objc private func removeLine() { bar.remove(self) }
}
