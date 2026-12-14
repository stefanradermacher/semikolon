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

/// Says what is wrong with the file, and steps through the places.
final class IssueBar: NSView, TopBar {
    private static let lineHeight: CGFloat = 24

    var show: ((_ record: Int, _ column: Int) -> Void)?
    var close: (() -> Void)?

    private let lines = NSStackView()
    private var issues: [FileIssue] = []
    /// The place last shown, per issue.
    private var steps: [Int] = []

    var height: CGFloat { CGFloat(issues.count) * Self.lineHeight + 10 }

    init() {
        super.init(frame: .zero)
        lines.orientation = .vertical
        lines.alignment = .leading
        lines.spacing = 0
        let dismiss = NSButton(image: NSImage(systemSymbolName: "xmark.circle",
                                              accessibilityDescription: String(localized: "Hinweis schließen"))!,
                               target: self, action: #selector(dismissBar))
        dismiss.isBordered = false
        let line = NSBox()
        line.boxType = .separator
        for view in [lines, dismiss, line] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            lines.topAnchor.constraint(equalTo: topAnchor, constant: 5),
            lines.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            dismiss.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
            dismiss.topAnchor.constraint(equalTo: topAnchor, constant: 9),
            line.leadingAnchor.constraint(equalTo: leadingAnchor),
            line.trailingAnchor.constraint(equalTo: trailingAnchor),
            line.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.systemYellow.withAlphaComponent(0.12).setFill()
        bounds.fill()
    }

    func set(_ issues: [FileIssue]) {
        self.issues = issues
        steps = Array(repeating: -1, count: issues.count)
        lines.views.forEach { $0.removeFromSuperview() }
        for (index, issue) in issues.enumerated() {
            let icon = NSImageView(image: NSImage(systemSymbolName: "exclamationmark.triangle.fill",
                                                  accessibilityDescription: nil)!)
            icon.contentTintColor = .systemYellow
            let text = NSTextField(labelWithString: Self.describe(issue))
            let button = NSButton(title: String(localized: "Zeigen"), target: self, action: #selector(step(_:)))
            button.controlSize = .small
            button.tag = index
            let row = NSStackView(views: [icon, text, button])
            row.heightAnchor.constraint(equalToConstant: Self.lineHeight).isActive = true
            lines.addArrangedSubview(row)
        }
    }

    private static func describe(_ issue: FileIssue) -> String {
        let count = issue.count
        switch issue.kind {
        case .unevenRows(let expected):
            return count == 1 ? String(localized: "1 Zeile hat nicht \(expected) Spalten")
                : String(localized: "\(count) Zeilen haben nicht \(expected) Spalten")
        case .strayQuote:
            return count == 1 ? String(localized: "1 Zeile mit falsch gesetzten Anführungszeichen")
                : String(localized: "\(count) Zeilen mit falsch gesetzten Anführungszeichen")
        case .unclosedQuote:
            return String(localized: "Ein Anführungszeichen wird nicht geschlossen")
        case .unreadable:
            return count == 1 ? String(localized: "1 Zeile mit unlesbaren Zeichen")
                : String(localized: "\(count) Zeilen mit unlesbaren Zeichen")
        }
    }

    @objc private func step(_ sender: NSButton) {
        let index = sender.tag
        steps[index] = (steps[index] + 1) % issues[index].places.count
        let place = issues[index].places[steps[index]]
        show?(place.record, place.column)
    }

    @objc private func dismissBar() { close?() }
}
