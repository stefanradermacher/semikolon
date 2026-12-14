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

/// The bar above the grid for searching and, in its second line, replacing.
final class SearchBar: NSView, NSSearchFieldDelegate, TopBar {
    let field = NSSearchField()
    private let replacement = NSTextField(string: "")
    private let count = NSTextField(labelWithString: "")
    private let preview = NSTextField(labelWithString: "")
    private let caseSensitive = NSButton(checkboxWithTitle: String(localized: "Groß/klein"), target: nil, action: nil)
    private let wholeCell = NSButton(checkboxWithTitle: String(localized: "Ganze Zelle"), target: nil, action: nil)
    private let regex = NSButton(checkboxWithTitle: String(localized: "RegEx"), target: nil, action: nil)
    let selectionOnly = NSButton(checkboxWithTitle: String(localized: "Nur gewählte Spalten"), target: nil, action: nil)
    private let replaceOne = NSButton(title: String(localized: "Ersetzen"), target: nil, action: nil)
    private let replaceAll = NSButton(title: String(localized: "Alle ersetzen"), target: nil, action: nil)
    private let replaceLine = NSStackView()

    /// The wait after the last keystroke before searching, long enough for the next one.
    private static let typingPause = 0.4
    private var pending: DispatchWorkItem?

    var queryChanged: (() -> Void)?
    var step: ((_ forward: Bool) -> Void)?
    var replace: ((_ all: Bool) -> Void)?
    var replacementChanged: (() -> Void)?
    var close: (() -> Void)?

    var showsReplace: Bool {
        get { !replaceLine.isHidden }
        set { replaceLine.isHidden = !newValue }
    }

    var height: CGFloat { showsReplace ? 66 : 36 }
    var replacementText: String { replacement.stringValue }

    var query: SearchQuery? {
        SearchQuery(field.stringValue, caseSensitive: caseSensitive.state == .on, wholeCell: wholeCell.state == .on,
                    isRegex: regex.state == .on)
    }

    init() {
        super.init(frame: .zero)
        field.placeholderString = String(localized: "Suchen")
        field.delegate = self
        field.sendsSearchStringImmediately = false
        replacement.placeholderString = String(localized: "Ersetzen durch")
        replacement.delegate = self
        count.textColor = .secondaryLabelColor
        preview.textColor = .secondaryLabelColor
        preview.lineBreakMode = .byTruncatingTail
        preview.setContentCompressionResistancePriority(.init(1), for: .horizontal)
        for label in [count, preview] { label.font = .monospacedDigitSystemFont(ofSize: 11, weight: .regular) }

        let arrows = NSSegmentedControl(images: [NSImage(systemSymbolName: "chevron.left", accessibilityDescription: String(localized: "Rückwärts suchen"))!,
                                                 NSImage(systemSymbolName: "chevron.right", accessibilityDescription: String(localized: "Weitersuchen"))!],
                                        trackingMode: .momentary, target: self, action: #selector(arrow(_:)))
        let done = NSButton(title: String(localized: "Fertig"), target: self, action: #selector(finish))
        for button in [caseSensitive, wholeCell, regex, selectionOnly] {
            button.target = self
            button.action = #selector(optionChanged)
        }
        replaceOne.target = self
        replaceOne.action = #selector(one)
        replaceAll.target = self
        replaceAll.action = #selector(all)
        for control in [field, replacement, arrows, done, caseSensitive, wholeCell, regex, selectionOnly, replaceOne, replaceAll] as [NSControl] {
            control.controlSize = .small
            control.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        }
        for input in [field, replacement] { input.widthAnchor.constraint(equalToConstant: 220).isActive = true }

        let findLine = NSStackView(views: [field, arrows, count, caseSensitive, wholeCell, regex, selectionOnly, NSView(), done])
        replaceLine.setViews([replacement, replaceOne, replaceAll, preview], in: .leading)
        replaceLine.isHidden = true
        let lines = NSStackView(views: [findLine, replaceLine])
        lines.orientation = .vertical
        lines.alignment = .leading
        lines.spacing = 6
        let line = NSBox()
        line.boxType = .separator
        for view in [lines, line] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            lines.topAnchor.constraint(equalTo: topAnchor, constant: 6),
            lines.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 10),
            lines.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            findLine.widthAnchor.constraint(equalTo: lines.widthAnchor),
            line.bottomAnchor.constraint(equalTo: bottomAnchor),
            line.leadingAnchor.constraint(equalTo: leadingAnchor),
            line.trailingAnchor.constraint(equalTo: trailingAnchor),
        ])
        update(matches: 0, preview: "")
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    func update(matches: Int, preview text: String) {
        count.stringValue = field.stringValue.isEmpty ? ""
            : query == nil ? String(localized: "Ausdruck unvollständig")
            : matches == 1 ? String(localized: "1 Treffer") : String(localized: "\(matches) Treffer")
        preview.stringValue = text
        replaceOne.isEnabled = !text.isEmpty
        replaceAll.isEnabled = matches > 0
        replaceAll.title = matches > 0 ? String(localized: "Alle ersetzen (\(matches))") : String(localized: "Alle ersetzen")
    }

    func controlTextDidChange(_ notification: Notification) {
        if notification.object as? NSTextField === replacement {
            replacementChanged?()
            return
        }
        pending?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.searchNow() }
        pending = work
        // An emptied field takes the marks away at once.
        DispatchQueue.main.asyncAfter(deadline: .now() + (field.stringValue.isEmpty ? 0 : Self.typingPause), execute: work)
    }

    private func searchNow() {
        pending?.cancel()
        pending = nil
        queryChanged?()
    }

    /// Before anything that needs the matches: searches what has been typed, if that is still waiting.
    func flush() {
        if pending != nil { searchNow() }
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(insertNewline(_:)):
            flush()
            if control === replacement { replace?(false) }
            else { step?(NSApp.currentEvent?.modifierFlags.contains(.shift) != true) }
        case #selector(cancelOperation(_:)):
            close?()
        default:
            return false
        }
        return true
    }

    @objc private func optionChanged() { searchNow() }
    @objc private func arrow(_ sender: NSSegmentedControl) {
        flush()
        step?(sender.selectedSegment == 1)
    }
    @objc private func one() {
        flush()
        replace?(false)
    }
    @objc private func all() {
        flush()
        replace?(true)
    }
    @objc private func finish() { close?() }
}
