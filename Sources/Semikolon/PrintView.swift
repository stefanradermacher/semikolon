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

/// The table laid out on pages: the header line on each, the columns fitted to the paper's width or
/// carried on to further pages.
final class PrintView: NSView {
    private let titles: [String]
    private let widths: [CGFloat]
    private let rowCount: Int
    private let cell: (_ row: Int, _ column: Int) -> String
    private let look: TableLook
    private let name: String
    var fitsWidth = true

    private static let footerHeight: CGFloat = 20

    private var page = NSSize.zero
    private var scale: CGFloat = 1
    private var rowsPerPage = 1
    /// The columns that go side by side on one page.
    private var groups: [Range<Int>] = []
    private var pages = 1

    init(titles: [String], widths: [CGFloat], rowCount: Int, look: TableLook, name: String,
         cell: @escaping (_ row: Int, _ column: Int) -> String) {
        self.titles = titles
        self.widths = widths
        self.rowCount = rowCount
        self.look = look
        self.name = name
        self.cell = cell
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var isFlipped: Bool { true }

    func paginate(_ info: NSPrintInfo) {
        page = NSSize(width: floor(info.paperSize.width - info.leftMargin - info.rightMargin),
                      height: floor(info.paperSize.height - info.topMargin - info.bottomMargin))
        let total = widths.reduce(0, +)
        scale = fitsWidth && total > page.width ? page.width / total : 1
        let room = page.width / scale
        groups = []
        var start = 0, used: CGFloat = 0
        for (column, width) in widths.enumerated() {
            // Rounding must not push the last column of a fitted table over.
            if used + width > room + 0.5, column > start {
                groups.append(start..<column)
                start = column
                used = 0
            }
            used += width
        }
        groups.append(start..<widths.count)
        rowsPerPage = max(1, Int(((page.height - Self.footerHeight) / scale) / look.rowHeight) - 1)
        pages = max(1, (rowCount + rowsPerPage - 1) / rowsPerPage) * groups.count
        setFrameSize(NSSize(width: page.width, height: page.height * CGFloat(pages)))
    }

    override func knowsPageRange(_ range: NSRangePointer) -> Bool {
        if let info = NSPrintOperation.current?.printInfo { paginate(info) }
        range.pointee = NSRange(location: 1, length: pages)
        return true
    }

    override func rectForPage(_ number: Int) -> NSRect {
        NSRect(x: 0, y: CGFloat(number - 1) * page.height, width: page.width, height: page.height)
    }

    override func draw(_ dirtyRect: NSRect) {
        guard page.height > 0, !groups.isEmpty else { return }
        let first = max(0, Int(dirtyRect.minY / page.height))
        let last = min(pages - 1, Int((dirtyRect.maxY - 1) / page.height))
        guard first <= last else { return }
        for index in first...last { drawPage(index) }
    }

    private func drawPage(_ index: Int) {
        let top = CGFloat(index) * page.height
        let rowPages = pages / groups.count
        // All rows of the first columns, then those of the next.
        let group = groups[index / rowPages]
        let start = index % rowPages * rowsPerPage
        let rows = start..<min(start + rowsPerPage, rowCount)

        NSGraphicsContext.saveGraphicsState()
        let transform = NSAffineTransform()
        transform.translateX(by: 0, yBy: top)
        transform.scale(by: scale)
        transform.concat()
        let width = min(group.reduce(0) { $0 + widths[$1] }, page.width / scale)
        let height = look.rowHeight * CGFloat(rows.count + 1)
        NSColor(white: 0.9, alpha: 1).setFill()
        NSRect(x: 0, y: 0, width: width, height: look.rowHeight).fill()
        func draw(_ text: String, font: NSFont, column: Int, x: CGFloat, line: Int) {
            let style = NSMutableParagraphStyle()
            style.lineBreakMode = .byTruncatingTail
            let shown = text.contains(where: \.isNewline) ? text.split(whereSeparator: \.isNewline).joined(separator: " ") : text
            let textHeight = ceil(font.ascender - font.descender)
            (shown as NSString).draw(with: NSRect(x: x + look.padding,
                                                  y: CGFloat(line) * look.rowHeight + floor((look.rowHeight - textHeight) / 2),
                                                  width: max(0, min(widths[column], width - x) - 2 * look.padding), height: textHeight),
                                     options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine],
                                     attributes: [.font: font, .foregroundColor: NSColor.black, .paragraphStyle: style])
        }
        var x: CGFloat = 0
        for column in group {
            draw(titles[column], font: look.headerFont, column: column, x: x, line: 0)
            for (line, row) in rows.enumerated() { draw(cell(row, column), font: look.font, column: column, x: x, line: line + 1) }
            x += widths[column]
        }
        NSColor(white: 0.7, alpha: 1).setFill()
        for line in 0...rows.count + 1 { NSRect(x: 0, y: CGFloat(line) * look.rowHeight, width: width, height: 0.5).fill() }
        x = 0
        NSRect(x: 0, y: 0, width: 0.5, height: height).fill()
        for column in group {
            x += widths[column]
            NSRect(x: min(x, width) - 0.5, y: 0, width: 0.5, height: height).fill()
        }
        NSGraphicsContext.restoreGraphicsState()

        let footer = String(localized: "\(name) – Seite \(index + 1) von \(pages)") as NSString
        let attributes: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 9), .foregroundColor: NSColor.darkGray]
        let size = footer.size(withAttributes: attributes)
        footer.draw(at: NSPoint(x: (page.width - size.width) / 2, y: top + page.height - size.height), withAttributes: attributes)
    }
}

/// The choice Semikolon adds to the print panel.
final class PrintOptions: NSViewController, NSPrintPanelAccessorizing {
    private let printed: PrintView
    @objc dynamic var fitsWidth = true {
        didSet { printed.fitsWidth = fitsWidth }
    }

    init(_ printed: PrintView) {
        self.printed = printed
        super.init(nibName: nil, bundle: nil)
        title = "Semikolon"
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func loadView() {
        let box = NSButton(checkboxWithTitle: String(localized: "Auf Seitenbreite anpassen"), target: self, action: #selector(toggle(_:)))
        box.state = fitsWidth ? .on : .off
        let stack = NSStackView(views: [box])
        stack.edgeInsets = NSEdgeInsets(top: 8, left: 8, bottom: 8, right: 8)
        stack.frame = NSRect(x: 0, y: 0, width: 300, height: 40)
        view = stack
    }

    @objc private func toggle(_ sender: NSButton) { fitsWidth = sender.state == .on }

    func localizedSummaryItems() -> [[NSPrintPanel.AccessorySummaryKey: String]] {
        [[.itemName: String(localized: "Auf Seitenbreite anpassen"),
          .itemDescription: fitsWidth ? String(localized: "Ja") : String(localized: "Nein")]]
    }

    func keyPathsForValuesAffectingPreview() -> Set<String> { ["fitsWidth"] }
}
