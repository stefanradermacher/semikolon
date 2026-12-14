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
final class FilterBar: NSView, NSTokenFieldDelegate, TopBar {
    private let match = NSPopUpButton(frame: .zero, pullsDown: false)
    private let caseSensitive = NSButton(checkboxWithTitle: String(localized: "Groß/klein"), target: nil, action: nil)
    private let lines = NSStackView()
    private var conditionLines: [ConditionLine] = []
    private var pending: DispatchWorkItem?

    /// The names of the table's columns, for the pop-up buttons.
    var columnTitles: () -> [String] = { [] }
    /// Values of a column that begin with what has been typed, for the fields with several values.
    var suggestions: (_ column: Int, _ prefix: String) -> [String] = { _, _ in [] }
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

    /// The list condition of a column, if there is one.
    func listCondition(column: Int) -> FilterCondition? {
        conditionLines.map(\.condition).first { $0.column == column && ($0.comparison == .oneOf || $0.comparison == .noneOf) }
    }

    /// Sets or removes the list condition of a column, from the values ticked in its popover.
    func pick(column: Int, _ choice: (values: [String], excluded: Bool)?) {
        let existing = conditionLines.first { line in
            let condition = line.condition
            return condition.column == column && (condition.comparison == .oneOf || condition.comparison == .noneOf)
        }
        guard let choice else {
            if let existing { remove(existing) }
            return
        }
        let line: ConditionLine
        if let existing {
            line = existing
        } else {
            line = ConditionLine(titles: columnTitles(), condition: FilterCondition(column: column), bar: self)
            conditionLines.append(line)
            lines.addArrangedSubview(line.view)
        }
        line.pick(choice.values, excluded: choice.excluded)
        heightChanged?()
        changed()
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
        if control is NSTokenField {
            // ↩ belongs to the field, which makes a token of the text; filter afterwards.
            if selector == #selector(insertNewline(_:)) {
                DispatchQueue.main.async { [weak self] in self?.changed() }
            }
            return false
        }
        switch selector {
        case #selector(insertNewline(_:)): changed()
        case #selector(cancelOperation(_:)): finish()
        default: return false
        }
        return true
    }

    func controlTextDidEndEditing(_ notification: Notification) {
        if notification.object is NSTokenField { changed() }
    }

    func tokenField(_ tokenField: NSTokenField, completionsForSubstring substring: String, indexOfToken tokenIndex: Int,
                    indexOfSelectedItem selectedIndex: UnsafeMutablePointer<Int>?) -> [Any]? {
        // Nothing preselected: ↩ keeps what was typed.
        selectedIndex?.pointee = -1
        guard let line = conditionLines.first(where: { $0.tokens === tokenField }) else { return [] }
        return suggestions(line.condition.column, substring)
    }
}

/// Column, comparison and value of one condition.
private final class ConditionLine: NSObject {
    let view = NSStackView()
    let value = NSTextField(string: "")
    let tokens = NSTokenField()
    private let upper = NSTextField(string: "")
    private let and = NSTextField(labelWithString: String(localized: "und"))
    private let columns = NSPopUpButton(frame: .zero, pullsDown: false)
    private let comparisons = NSPopUpButton(frame: .zero, pullsDown: false)
    private unowned let bar: FilterBar
    /// Ticked in the popover of the column. Few values are shown as tokens, many only counted.
    private var exactCase = false
    private var many: [String]?
    private let count = NSTextField(labelWithString: "")

    func pick(_ values: [String], excluded: Bool) {
        comparisons.selectItem(at: FilterCondition.Operator.allCases.firstIndex(of: excluded ? .noneOf : .oneOf)!)
        exactCase = true
        many = values.count > 30 ? values : nil
        tokens.objectValue = many == nil ? values.map { $0.isEmpty ? ColumnToolsController.emptyTitle : $0 } : []
        count.stringValue = String(localized: "\(values.count) Werte aus der Werteliste")
        showFields()
    }

    var condition: FilterCondition {
        FilterCondition(column: max(columns.indexOfSelectedItem, 0),
                        comparison: FilterCondition.Operator.allCases[max(comparisons.indexOfSelectedItem, 0)],
                        value: value.stringValue, upper: upper.stringValue,
                        values: many ?? finishedTokens.map { exactCase && $0 == ColumnToolsController.emptyTitle ? "" : $0 },
                        exactCase: exactCase)
    }

    /// The values that are tokens already; text still being typed does not count yet.
    private var finishedTokens: [String] {
        let all = tokens.objectValue as? [String] ?? []
        guard let editor = tokens.currentEditor() else { return all }
        // In the editor a token is one attachment character; a run of other characters is unfinished text.
        var finished: [String] = [], index = 0, inText = false
        for character in editor.string {
            if character == "\u{FFFC}" {
                if index < all.count { finished.append(all[index]) }
                index += 1
                inText = false
            } else if !inText {
                index += 1
                inText = true
            }
        }
        return finished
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
        // ↩ and ⇥ finish a value anyway; a comma belongs to values like 1,5.
        tokens.tokenizingCharacterSet = CharacterSet(charactersIn: ";\t\n\r")
        tokens.completionDelay = 0.2
        tokens.controlSize = .small
        tokens.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        tokens.cell?.wraps = false
        tokens.cell?.isScrollable = true
        tokens.placeholderString = String(localized: "Werte, jeweils mit ↩ abschließen")
        tokens.widthAnchor.constraint(equalToConstant: 380).isActive = true
        tokens.delegate = bar
        value.delegate = bar
        upper.delegate = bar
        columns.target = bar
        columns.action = #selector(FilterBar.changed)
        comparisons.target = self
        comparisons.action = #selector(comparisonChanged)
        count.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        count.textColor = .secondaryLabelColor
        view.setViews([columns, comparisons, value, tokens, count, and, upper, remove], in: .leading)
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
        let comparison = FilterCondition.Operator.allCases[max(comparisons.indexOfSelectedItem, 0)]
        value.isHidden = !comparison.needsValue
        tokens.isHidden = !comparison.takesList || many != nil
        count.isHidden = !comparison.takesList || many == nil
        and.isHidden = comparison != .between
        upper.isHidden = comparison != .between
    }

    @objc private func comparisonChanged() {
        if !FilterCondition.Operator.allCases[max(comparisons.indexOfSelectedItem, 0)].takesList {
            many = nil
            exactCase = false
        }
        // A value already typed becomes the first of the list.
        if condition.comparison.takesList, !value.stringValue.isEmpty, finishedTokens.isEmpty {
            tokens.objectValue = [value.stringValue]
        }
        showFields()
        bar.changed()
    }

    @objc private func removeLine() { bar.remove(self) }
}
