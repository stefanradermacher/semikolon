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

/// How to split: after so many rows, or by the values of a column.
final class SplitOptions: NSObject, NSTextFieldDelegate {
    let view: NSView
    private let byCount = NSButton(radioButtonWithTitle: String(localized: "Nach Zeilenzahl:"), target: nil, action: nil)
    private let byValue = NSButton(radioButtonWithTitle: String(localized: "Nach den Werten der Spalte:"), target: nil, action: nil)
    private let count = NSTextField(string: "1000")
    private let columns = NSPopUpButton(frame: .zero, pullsDown: false)

    /// The column to split by, or nil to split by size.
    var column: Int? { byValue.state == .on ? columns.indexOfSelectedItem : nil }
    var size: Int { max(1, Int(count.stringValue.filter(\.isNumber)) ?? 1000) }

    init(columns titles: [String], selected: Int) {
        let grid = NSGridView(views: [[byCount, count], [byValue, columns]])
        grid.rowAlignment = .firstBaseline
        grid.frame = NSRect(x: 0, y: 0, width: 360, height: 60)
        view = grid
        super.init()
        // Titles may repeat; the menu keeps every one.
        for title in titles {
            columns.menu?.addItem(NSMenuItem(title: title, action: nil, keyEquivalent: ""))
        }
        columns.selectItem(at: min(selected, titles.count - 1))
        count.widthAnchor.constraint(equalToConstant: 80).isActive = true
        columns.widthAnchor.constraint(lessThanOrEqualToConstant: 160).isActive = true
        for button in [byCount, byValue] {
            button.target = self
            button.action = #selector(choose(_:))
        }
        columns.target = self
        columns.action = #selector(chooseColumn)
        count.delegate = self
        byCount.state = .on
    }

    @objc private func choose(_ sender: NSButton) {
        byCount.state = sender === byCount ? .on : .off
        byValue.state = sender === byValue ? .on : .off
    }

    @objc private func chooseColumn() { choose(byValue) }

    func controlTextDidChange(_ notification: Notification) { choose(byCount) }
}
