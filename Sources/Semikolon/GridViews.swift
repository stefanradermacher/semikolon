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

/// Text in one cell: a single line, cut off at the right edge.
private func drawText(_ text: String, in rect: NSRect, padding: CGFloat, font: NSFont, color: NSColor = .labelColor,
                  alignment: NSTextAlignment = .left) {
    guard !text.isEmpty else { return }
    let style = NSMutableParagraphStyle()
    style.lineBreakMode = .byTruncatingTail
    style.alignment = alignment
    let line = text.contains(where: \.isNewline) ? text.split(whereSeparator: \.isNewline).joined(separator: " ⏎ ") : text
    let height = ceil(font.ascender - font.descender)
    let box = NSRect(x: rect.minX + padding, y: rect.minY + floor((rect.height - height) / 2), width: rect.width - 2 * padding + 1,
                     height: height)
    (line as NSString).draw(with: box, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine],
                            attributes: [.font: font, .foregroundColor: color, .paragraphStyle: style])
}

private func fillRect(_ rect: NSRect, _ color: NSColor) {
    color.setFill()
    rect.fill()
}

/// The context menu of a row or column header. A context menu looks for the target of an action from
/// the clicked view upwards: that finds the window controller, but not the cells, which are beside
/// the headers. So they are named for the clipboard commands.
private func headerMenu(columns: Bool, cells: CellsView) -> NSMenu {
    let menu = NSMenu()
    func add(_ title: String, _ action: Selector) {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        if [#selector(CellsView.cut(_:)), #selector(CellsView.copy(_:)), #selector(CellsView.paste(_:)),
            #selector(CellsView.copyAsMarkdown(_:)), #selector(CellsView.copyAsHTML(_:))].contains(action) {
            item.target = cells
        }
        menu.addItem(item)
    }
    add(String(localized: "Ausschneiden"), #selector(CellsView.cut(_:)))
    add(String(localized: "Kopieren"), #selector(CellsView.copy(_:)))
    add(String(localized: "Als Markdown kopieren"), #selector(CellsView.copyAsMarkdown(_:)))
    add(String(localized: "Als HTML kopieren"), #selector(CellsView.copyAsHTML(_:)))
    add(String(localized: "Einsetzen"), #selector(CellsView.paste(_:)))
    menu.addItem(.separator())
    if columns {
        add(String(localized: "Spaltenwerkzeuge …"), #selector(TableWindowController.showColumnTools(_:)))
        add(String(localized: "Nach dieser Spalte filtern …"), #selector(TableWindowController.filterByColumn(_:)))
        add(String(localized: "Aufsteigend sortieren"), #selector(TableWindowController.sortAscending(_:)))
        add(String(localized: "Absteigend sortieren"), #selector(TableWindowController.sortDescending(_:)))
        menu.addItem(.separator())
        add(String(localized: "Spalte links einfügen"), #selector(TableWindowController.insertColumnLeft(_:)))
        add(String(localized: "Spalte rechts einfügen"), #selector(TableWindowController.insertColumnRight(_:)))
        add(String(localized: "Spalten duplizieren"), #selector(TableWindowController.duplicateSelection(_:)))
        add(String(localized: "Bis hier fixieren"), #selector(TableWindowController.freezeColumns(_:)))
        add(String(localized: "Fixierung aufheben"), #selector(TableWindowController.unfreeze(_:)))
        add(String(localized: "Spalten ausblenden"), #selector(TableWindowController.hideColumns(_:)))
        add(String(localized: "Alle Spalten einblenden"), #selector(TableWindowController.showAllColumns(_:)))
        add(String(localized: "Ausgewählte Spalten löschen"), #selector(TableWindowController.deleteSelectedColumns(_:)))
        menu.addItem(.separator())
        add(String(localized: "Spalten nach links verschieben"), #selector(TableWindowController.moveColumnsLeft(_:)))
        add(String(localized: "Spalten nach rechts verschieben"), #selector(TableWindowController.moveColumnsRight(_:)))
        menu.addItem(.separator())
        add(String(localized: "Spalte teilen …"), #selector(TableWindowController.splitSelectedColumn(_:)))
        add(String(localized: "Spalten verbinden …"), #selector(TableWindowController.joinSelectedColumns(_:)))
    } else {
        add(String(localized: "Zeile darüber einfügen"), #selector(TableWindowController.insertRowAbove(_:)))
        add(String(localized: "Zeile darunter einfügen"), #selector(TableWindowController.insertRowBelow(_:)))
        add(String(localized: "Zeilen duplizieren"), #selector(TableWindowController.duplicateSelection(_:)))
        add(String(localized: "Ausgewählte Zeilen löschen"), #selector(TableWindowController.deleteSelectedRows(_:)))
        menu.addItem(.separator())
        add(String(localized: "Bis hier fixieren"), #selector(TableWindowController.freezeRows(_:)))
        add(String(localized: "Fixierung aufheben"), #selector(TableWindowController.unfreeze(_:)))
        menu.addItem(.separator())
        add(String(localized: "Zeilen nach oben verschieben"), #selector(TableWindowController.moveRowsUp(_:)))
        add(String(localized: "Zeilen nach unten verschieben"), #selector(TableWindowController.moveRowsDown(_:)))
    }
    return menu
}

/// The menu of a selection of cells: what concerns their content, then their rows and columns.
private func cellMenu(cells: CellsView) -> NSMenu {
    let menu = NSMenu()
    func add(_ title: String, _ action: Selector, target: AnyObject? = nil) {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: "")
        item.target = target
        menu.addItem(item)
    }
    add(String(localized: "Ausschneiden"), #selector(CellsView.cut(_:)), target: cells)
    add(String(localized: "Kopieren"), #selector(CellsView.copy(_:)), target: cells)
    add(String(localized: "Als Markdown kopieren"), #selector(CellsView.copyAsMarkdown(_:)), target: cells)
    add(String(localized: "Als HTML kopieren"), #selector(CellsView.copyAsHTML(_:)), target: cells)
    add(String(localized: "Einsetzen"), #selector(CellsView.paste(_:)), target: cells)
    add(String(localized: "Inhalt löschen"), #selector(CellsView.clearContents(_:)), target: cells)
    let restore = cells.restoreItems()
    if !restore.isEmpty {
        menu.addItem(.separator())
        restore.forEach(menu.addItem)
    }
    menu.addItem(.separator())
    add(String(localized: "Zeile darüber einfügen"), #selector(TableWindowController.insertRowAbove(_:)))
    add(String(localized: "Zeile darunter einfügen"), #selector(TableWindowController.insertRowBelow(_:)))
    add(String(localized: "Spalte links einfügen"), #selector(TableWindowController.insertColumnLeft(_:)))
    add(String(localized: "Spalte rechts einfügen"), #selector(TableWindowController.insertColumnRight(_:)))
    menu.addItem(.separator())
    add(String(localized: "Zeilen duplizieren"), #selector(TableWindowController.duplicateSelection(_:)))
    add(String(localized: "Ausgewählte Zeilen löschen"), #selector(TableWindowController.deleteSelectedRows(_:)))
    add(String(localized: "Ausgewählte Spalten löschen"), #selector(TableWindowController.deleteSelectedColumns(_:)))
    menu.addItem(.separator())
    add(String(localized: "Nach dieser Spalte filtern …"), #selector(TableWindowController.filterByColumn(_:)))
    add(String(localized: "Aufsteigend sortieren"), #selector(TableWindowController.sortAscending(_:)))
    add(String(localized: "Absteigend sortieren"), #selector(TableWindowController.sortDescending(_:)))
    return menu
}

/// The corner that marks a cell as changed.
private func drawEditedCorner(of rect: NSRect) {
    let size: CGFloat = 7
    let path = NSBezierPath()
    path.move(to: NSPoint(x: rect.maxX - size - 1, y: rect.minY))
    path.line(to: NSPoint(x: rect.maxX - 1, y: rect.minY))
    path.line(to: NSPoint(x: rect.maxX - 1, y: rect.minY + size))
    path.close()
    GridColors.editedCorner.setFill()
    path.fill()
}

/// The scrolling cells.
final class CellsView: NSView, NSMenuItemValidation {
    private unowned let sheet: SheetView

    init(sheet: SheetView) {
        self.sheet = sheet
        super.init(frame: .zero)
        clipsToBounds = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var isFlipped: Bool { true }
    override var isOpaque: Bool { true }
    override var acceptsFirstResponder: Bool { true }

    /// Frozen cells are drawn over the others wherever the view stands, which rules out drawing ahead.
    override class var isCompatibleWithResponsiveScrolling: Bool { false }

    override func draw(_ dirtyRect: NSRect) {
        let area = dirtyRect.intersection(bounds)
        let seen = sheet.scrollView.contentView.bounds
        let width = sheet.frozenWidth, height = sheet.frozenHeight
        draw(area, shift: .zero)
        // The frozen strips: rows, columns, and where both meet.
        if height > 0 {
            draw(area.intersection(NSRect(x: bounds.minX, y: seen.minY, width: bounds.width, height: height)),
                 shift: NSPoint(x: 0, y: seen.minY))
        }
        if width > 0 {
            draw(area.intersection(NSRect(x: seen.minX, y: bounds.minY, width: width, height: bounds.height)),
                 shift: NSPoint(x: seen.minX, y: 0))
        }
        if width > 0, height > 0 {
            draw(area.intersection(NSRect(x: seen.minX, y: seen.minY, width: width, height: height)), shift: seen.origin)
        }
        if height > 0 { fillRect(NSRect(x: area.minX, y: seen.minY + height - 2, width: area.width, height: 2), GridColors.frozenLine) }
        if width > 0 { fillRect(NSRect(x: seen.minX + width - 2, y: area.minY, width: 2, height: area.height), GridColors.frozenLine) }
        if let drop = sheet.dropLine {
            let height = sheet.style.rowHeight
            if drop.kind == .rows {
                let y = CGFloat(drop.index) * height + (sheet.frozenHeight > 0 && drop.index <= sheet.frozenRows ? seen.minY : 0)
                fillRect(NSRect(x: area.minX, y: max(y - 2, 0), width: area.width, height: 3), .controlAccentColor)
            } else {
                let x = sheet.left(of: drop.index) + (sheet.frozenWidth > 0 && drop.index <= sheet.frozenColumns ? seen.minX : 0)
                fillRect(NSRect(x: max(x - 2, 0), y: area.minY, width: 3, height: area.height), .controlAccentColor)
            }
        }
    }

    /// The cells that show in `area` when the grid is moved by `shift`.
    private func draw(_ area: NSRect, shift: NSPoint) {
        guard !area.isEmpty else { return }
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        area.clip()
        fillRect(area, GridColors.background)
        let height = sheet.style.rowHeight
        let firstRow = max(0, Int((area.minY - shift.y) / height)), lastRow = Int((area.maxY - shift.y) / height)
        let firstColumn = sheet.column(at: max(0, area.minX - shift.x)), lastColumn = sheet.column(at: max(0, area.maxX - shift.x))

        if TableStyle.shadesRows {
            for row in firstRow...max(firstRow, lastRow) where row % 2 == 1 {
                fillRect(NSRect(x: area.minX, y: CGFloat(row) * height + shift.y, width: area.width, height: height), GridColors.stripe)
            }
        }
        if TableStyle.highlightsRow || TableStyle.highlightsColumn {
            let cursor = sheet.selection.anchor
            if TableStyle.highlightsRow, (firstRow...max(firstRow, lastRow)).contains(cursor.row) {
                fillRect(NSRect(x: area.minX, y: CGFloat(cursor.row) * height + shift.y, width: area.width, height: height), GridColors.cursor)
            }
            if TableStyle.highlightsColumn, !sheet.isHidden(cursor.column), cursor.column < sheet.dataColumns {
                let column = sheet.rect(of: GridPosition(row: 0, column: cursor.column)).offsetBy(dx: shift.x, dy: 0)
                fillRect(NSRect(x: column.minX, y: area.minY, width: column.width, height: area.height), GridColors.cursor)
            }
        }
        for row in firstRow...max(firstRow, lastRow) {
            for column in firstColumn...max(firstColumn, lastColumn) where !sheet.isHidden(column) {
                let position = GridPosition(row: row, column: column)
                let rect = sheet.rect(of: position).offsetBy(dx: shift.x, dy: shift.y)
                let isSelected = sheet.isRowSelected(row) && sheet.isColumnSelected(column)
                let isFocus = isSelected && sheet.selection.kind == .cells && sheet.selection.anchor == position
                let change = sheet.change(at: position)
                if let change, !isSelected { fillRect(rect, change.isEdit ? GridColors.edited : GridColors.added) }
                if isSelected { fillRect(rect, isFocus ? GridColors.focus : GridColors.range) }
                if !isFocus, sheet.isMatch(position) { fillRect(rect, GridColors.match) }
                if row < sheet.dataRows, column < sheet.dataColumns {
                    drawText(sheet.text(at: position), in: rect, padding: sheet.style.padding, font: sheet.style.font)
                }
                if change?.isEdit == true { drawEditedCorner(of: rect) }
            }
        }
        for row in firstRow...max(firstRow, lastRow) {
            fillRect(NSRect(x: area.minX, y: CGFloat(row + 1) * height - 1 + shift.y, width: area.width, height: 1), GridColors.line)
        }
        for column in firstColumn...max(firstColumn, lastColumn) {
            fillRect(NSRect(x: sheet.left(of: column + 1) - 1 + shift.x, y: area.minY, width: 1, height: area.height), GridColors.line)
        }
    }

    private func position(of event: NSEvent) -> GridPosition {
        let point = convert(event.locationInWindow, from: nil)
        return GridPosition(row: max(0, sheet.row(atCellsY: point.y)), column: sheet.column(atCellsX: point.x))
    }

    // MARK: Changes against the file

    /// The cells of the selection that were edited, or nil if none: the item that puts them back, then the one
    /// that puts back everything in their rows.
    func restoreItems() -> [NSMenuItem] {
        guard TableStyle.highlightsChanges, let document = sheet.document else { return [] }
        let (records, columns) = sheet.restorableSelection
        var first: String?
        var several = false
        search: for record in records {
            for column in columns {
                guard case .edited(let original)? = document.change(row: record, column: column) else { continue }
                if first == nil { first = original } else { several = true; break search }
            }
        }
        guard let first else { return [] }
        var items: [NSMenuItem] = []
        let title = several ? String(localized: "Originalinhalte wiederherstellen")
            : String(localized: "Original wiederherstellen: „\(Self.shortened(first))“")
        let item = NSMenuItem(title: title, action: #selector(restoreOriginals(_:)), keyEquivalent: "")
        item.target = self
        items.append(item)
        if records.contains(where: { document.hasEdits(inRecord: $0) }) {
            let rows = NSMenuItem(title: records.count == 1 ? String(localized: "Alle Änderungen dieser Zeile verwerfen")
                                  : String(localized: "Alle Änderungen dieser Zeilen verwerfen"),
                                  action: #selector(restoreRowOriginals(_:)), keyEquivalent: "")
            rows.target = self
            items.append(rows)
        }
        return items
    }

    private static func shortened(_ text: String) -> String {
        let line = text.split(whereSeparator: \.isNewline).first.map(String.init) ?? text
        return line.count > 24 || line != text ? String(line.prefix(24)) + "…" : line.isEmpty ? String(localized: "leer") : line
    }

    @objc func restoreOriginals(_ sender: Any?) {
        sheet.commitEditing()
        let (records, columns) = sheet.restorableSelection
        sheet.document?.restoreOriginals(records: records, columns: columns)
    }

    @objc func restoreRowOriginals(_ sender: Any?) {
        sheet.commitEditing()
        sheet.document?.restoreOriginals(inRecords: sheet.restorableSelection.records)
    }

    override func mouseDown(with event: NSEvent) {
        sheet.commitEditing()
        window?.makeFirstResponder(self)
        let position = position(of: event)
        if event.clickCount == 2 {
            sheet.beginEditing(position)
        } else {
            sheet.select(position, extend: event.modifierFlags.contains(.shift))
        }
    }

    override func mouseDragged(with event: NSEvent) {
        guard !sheet.isEditing else { return }
        autoscroll(with: event)
        sheet.select(position(of: event), extend: true, scroll: false)
    }

    /// A click within the selection keeps it, one outside selects the cell there. Whole rows or
    /// columns have the menu of their headers.
    override func menu(for event: NSEvent) -> NSMenu? {
        sheet.commitEditing()
        window?.makeFirstResponder(self)
        let position = position(of: event)
        if !sheet.isRowSelected(position.row) || !sheet.isColumnSelected(position.column) { sheet.select(position) }
        switch sheet.selection.kind {
        case .cells: return cellMenu(cells: self)
        case .rows: return headerMenu(columns: false, cells: self)
        case .columns: return headerMenu(columns: true, cells: self)
        }
    }

    @objc func clearContents(_ sender: Any?) { sheet.clearSelection() }

    // MARK: Keyboard

    override func keyDown(with event: NSEvent) {
        let text = event.characters ?? ""
        let isTyping = event.modifierFlags.intersection([.command, .control]).isEmpty
            && text.unicodeScalars.first.map { $0.value >= 32 && $0.value != 127 && !(0xF700...0xF8FF).contains($0.value) } == true
        if isTyping {
            sheet.beginEditing(sheet.selection.anchor, replacingWith: "")
            (window?.firstResponder as? NSTextView)?.keyDown(with: event)
        } else if event.keyCode == 53 {
            sheet.select(sheet.selection.anchor)
        } else if !jumpedToEdge(event) {
            interpretKeyEvents([event])
        }
    }

    override func doCommand(by selector: Selector) {
        if responds(to: selector) { perform(selector, with: nil) } else { super.doCommand(by: selector) }
    }

    override func moveUp(_ sender: Any?) { sheet.move(rows: -1, columns: 0) }
    override func moveDown(_ sender: Any?) { sheet.move(rows: 1, columns: 0) }
    override func moveLeft(_ sender: Any?) { sheet.move(rows: 0, columns: -1) }
    override func moveRight(_ sender: Any?) { sheet.move(rows: 0, columns: 1) }
    override func moveUpAndModifySelection(_ sender: Any?) { sheet.move(rows: -1, columns: 0, extend: true) }
    override func moveDownAndModifySelection(_ sender: Any?) { sheet.move(rows: 1, columns: 0, extend: true) }
    override func moveLeftAndModifySelection(_ sender: Any?) { sheet.move(rows: 0, columns: -1, extend: true) }
    override func moveRightAndModifySelection(_ sender: Any?) { sheet.move(rows: 0, columns: 1, extend: true) }
    override func insertTab(_ sender: Any?) { sheet.move(rows: 0, columns: 1) }
    override func insertBacktab(_ sender: Any?) { sheet.move(rows: 0, columns: -1) }
    override func insertNewline(_ sender: Any?) { sheet.beginEditing(sheet.selection.anchor) }
    override func deleteBackward(_ sender: Any?) { sheet.clearSelection() }
    override func deleteForward(_ sender: Any?) { sheet.clearSelection() }
    override func moveToLeftEndOfLine(_ sender: Any?) { jump(column: 0) }
    override func moveToRightEndOfLine(_ sender: Any?) { jump(column: sheet.dataColumns - 1) }
    override func moveToBeginningOfDocument(_ sender: Any?) { jump(row: 0) }
    override func moveToEndOfDocument(_ sender: Any?) { jump(row: sheet.dataRows - 1) }
    override func scrollToBeginningOfDocument(_ sender: Any?) { jump(row: 0) }
    override func scrollToEndOfDocument(_ sender: Any?) { jump(row: sheet.dataRows - 1) }
    override func scrollPageUp(_ sender: Any?) { sheet.move(rows: -page, columns: 0) }
    override func scrollPageDown(_ sender: Any?) { sheet.move(rows: page, columns: 0) }

    /// Home and End go to the ends of the row, with Command to the ends of the column.
    private func jumpedToEdge(_ event: NSEvent) -> Bool {
        let home: UInt16 = 115, end: UInt16 = 119
        guard event.keyCode == home || event.keyCode == end else { return false }
        let first = event.keyCode == home
        switch event.modifierFlags.intersection([.command, .shift, .option, .control]) {
        case []: jump(column: first ? 0 : sheet.dataColumns - 1)
        case .command: jump(row: first ? 0 : sheet.dataRows - 1)
        default: return false
        }
        return true
    }

    private var page: Int { max(1, Int(visibleRect.height / sheet.style.rowHeight) - 1) }

    private func jump(row: Int? = nil, column: Int? = nil) {
        sheet.select(GridPosition(row: row ?? sheet.selection.focus.row, column: column ?? sheet.selection.focus.column))
    }

    @objc override func selectAll(_ sender: Any?) { sheet.selectEverything() }

    // MARK: Clipboard

    @objc func copy(_ sender: Any?) { sheet.copySelection() }
    @objc func cut(_ sender: Any?) { sheet.cutSelection() }
    @objc func paste(_ sender: Any?) { sheet.paste() }
    @objc func copyAsMarkdown(_ sender: Any?) { sheet.copySelection(as: .markdown) }
    @objc func copyAsHTML(_ sender: Any?) { sheet.copySelection(as: .html) }

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        if sheet.document?.isReadOnly == true, item.action == #selector(cut(_:)) || item.action == #selector(paste(_:)) { return false }
        return item.action == #selector(paste(_:)) ? Clipboard.hasContent : true
    }
}

/// Column numbers, and below them the header row if there is one; it stays when the rows scroll.
final class ColumnHeaderView: NSView {
    private unowned let sheet: SheetView

    init(sheet: SheetView) {
        self.sheet = sheet
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var isFlipped: Bool { true }

    // MARK: The symbol of the column tools

    /// The column under the pointer, which shows the symbol.
    private var hovered: Int? {
        didSet { if hovered != oldValue { needsDisplay = true } }
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        trackingAreas.forEach(removeTrackingArea)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.mouseMoved, .mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
                                       owner: self))
    }

    override func mouseMoved(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        let column = column(atX: point.x)
        hovered = point.y < sheet.style.rowHeight && column < sheet.dataColumns ? column : nil
    }

    override func mouseExited(with event: NSEvent) { hovered = nil }

    /// Where the symbol of a column is, or nil if the column is too narrow for it.
    private func symbolRect(of column: Int) -> NSRect? {
        let width = sheet.width(of: column), height = sheet.style.rowHeight
        guard width >= 44, column < sheet.dataColumns else { return nil }
        return NSRect(x: x(of: column) + width - 20, y: floor((height - 15) / 2), width: 15, height: 15)
    }

    private static let symbol = NSImage(systemSymbolName: "chevron.down.circle.fill",
                                        accessibilityDescription: String(localized: "Spaltenwerkzeuge"))?
        .withSymbolConfiguration(.init(pointSize: 13, weight: .regular).applying(.init(paletteColors: [.white, .controlAccentColor])))

    /// How far the cells are scrolled to the right.
    private var offset: CGFloat { sheet.scrollView.contentView.bounds.minX }

    /// Where a column begins in this view, and which one is at a place; frozen ones do not move.
    private func x(of column: Int) -> CGFloat {
        sheet.left(of: column) - (sheet.frozenWidth > 0 && column < sheet.frozenColumns ? 0 : offset)
    }

    private func column(atX x: CGFloat) -> Int {
        sheet.column(at: max(0, x < sheet.frozenWidth ? x : x + offset))
    }

    override func draw(_ dirtyRect: NSRect) {
        fillRect(bounds, GridColors.header)
        let height = sheet.style.rowHeight
        let frozen = sheet.frozenWidth
        if sheet.headerOffset == 1 {
            fillRect(NSRect(x: 0, y: height, width: bounds.width, height: height), GridColors.headerRow)
        }
        let first = sheet.column(at: max(0, offset + frozen)), last = sheet.column(at: max(0, offset + bounds.width))
        NSGraphicsContext.saveGraphicsState()
        NSRect(x: frozen, y: 0, width: max(0, bounds.width - frozen), height: bounds.height).clip()
        for column in first...max(first, last) { drawColumn(column) }
        NSGraphicsContext.restoreGraphicsState()
        if frozen > 0 {
            for column in 0..<sheet.frozenColumns { drawColumn(column) }
        }
        for row in 1...(1 + sheet.headerOffset) {
            fillRect(NSRect(x: 0, y: CGFloat(row) * height - 1, width: bounds.width, height: 1), GridColors.line)
        }
        fillRect(NSRect(x: 0, y: bounds.height - 1, width: bounds.width, height: 1), GridColors.line)
        if frozen > 0 { fillRect(NSRect(x: frozen - 2, y: 0, width: 2, height: bounds.height), GridColors.frozenLine) }
        if let drop = sheet.dropLine, drop.kind == .columns {
            let shift = frozen > 0 && drop.index <= sheet.frozenColumns ? 0 : offset
            fillRect(NSRect(x: max(sheet.left(of: drop.index) - shift - 2, 0), y: 0, width: 3, height: bounds.height), .controlAccentColor)
        }
    }

    private func drawColumn(_ column: Int) {
        let height = sheet.style.rowHeight
        let x = x(of: column), width = sheet.width(of: column)
        if sheet.isHidden(column) {
            // A stronger line shows that columns are missing here.
            fillRect(NSRect(x: x - 2, y: 0, width: 3, height: height), .controlAccentColor)
            return
        }
        // Over what scrolled beneath a frozen column.
        fillRect(NSRect(x: x, y: 0, width: width, height: height), GridColors.header)
        if sheet.headerOffset == 1 { fillRect(NSRect(x: x, y: height, width: width, height: height), GridColors.headerRow) }
        let number = NSRect(x: x, y: 0, width: width, height: height)
        if sheet.isColumnSelected(column) { fillRect(number, GridColors.headerSelected) }
        drawText(sheet.columnLabels.title(of: column), in: number, padding: sheet.style.padding, font: sheet.style.numberFont, color: .secondaryLabelColor, alignment: .center)
        if sheet.headerOffset == 1 {
            let cell = NSRect(x: x, y: height, width: width, height: height)
            let position = GridPosition(row: -1, column: column)
            if sheet.isRowSelected(-1), sheet.isColumnSelected(column) {
                let isFocus = sheet.selection.kind == .cells && sheet.selection.anchor == position
                fillRect(cell, isFocus ? GridColors.focus : GridColors.range)
            }
            if let change = sheet.change(at: position), !(sheet.isRowSelected(-1) && sheet.isColumnSelected(column)) {
                fillRect(cell, change.isEdit ? GridColors.edited : GridColors.added)
            }
            if column < sheet.dataColumns { drawText(sheet.text(at: position), in: cell, padding: sheet.style.padding, font: sheet.style.headerFont) }
            if sheet.change(at: position)?.isEdit == true { drawEditedCorner(of: cell) }
        }
        fillRect(NSRect(x: x + width - 1, y: 0, width: 1, height: bounds.height), GridColors.line)
        if hovered == column, let rect = symbolRect(of: column) {
            Self.symbol?.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
        }
    }

    /// The data column whose right edge is under the pointer.
    private func divider(at x: CGFloat) -> Int? {
        // The edge of the last frozen column belongs to the frozen ones.
        let inCells = x < sheet.frozenWidth + (sheet.frozenWidth > 0 ? 4 : 0) ? x : x + offset
        let column = sheet.column(at: max(0, inCells))
        var before = column - 1
        while before >= 0, sheet.isHidden(before) { before -= 1 }
        for candidate in [before, column] where candidate >= 0 && candidate < sheet.dataColumns {
            if abs(sheet.left(of: candidate + 1) - inCells) <= 4 { return candidate }
        }
        return nil
    }

    override func resetCursorRects() {
        for column in 0..<sheet.dataColumns {
            let frozen = sheet.frozenWidth > 0 && column < sheet.frozenColumns
            let x = sheet.left(of: column + 1) - (frozen ? 0 : offset)
            if x > bounds.width + 4 { break }
            if x >= (frozen || sheet.frozenWidth == 0 ? -4 : sheet.frozenWidth + 4) {
                addCursorRect(NSRect(x: x - 4, y: 0, width: 8, height: sheet.style.rowHeight), cursor: .resizeLeftRight)
            }
        }
    }

    override func mouseDown(with event: NSEvent) {
        sheet.commitEditing()
        window?.makeFirstResponder(sheet.cellsView)
        let point = convert(event.locationInWindow, from: nil)
        let column = column(atX: point.x)
        let extend = event.modifierFlags.contains(.shift)
        if point.y < sheet.style.rowHeight {
            if let divided = divider(at: point.x) {
                if event.clickCount == 2 { sheet.fitColumn(divided) } else { resize(divided, from: event) }
                window?.invalidateCursorRects(for: self)
            } else if symbolRect(of: column)?.insetBy(dx: -3, dy: -3).contains(point) == true {
                sheet.select(GridPosition(row: 0, column: column), kind: .columns)
                sheet.columnTools?(column)
            } else {
                if event.clickCount == 2 {
                    sheet.toggleSort(by: column)
                    return
                }
                if event.modifierFlags.contains(.command) {
                    sheet.toggle(column, kind: .columns)
                    return
                }
                // A press on a selected column starts moving the selection; without movement it is a click.
                if !extend, sheet.selection.kind == .columns, sheet.isColumnSelected(column),
                   column < sheet.dataColumns, sheet.trackMove(of: .columns, from: event) { return }
                sheet.select(GridPosition(row: 0, column: column), kind: .columns, extend: extend)
            }
        } else if event.clickCount == 2 {
            sheet.beginEditing(GridPosition(row: -1, column: column))
        } else {
            sheet.select(GridPosition(row: -1, column: column), extend: extend, scroll: false)
        }
    }

    /// A right click on a column that is not selected selects it first.
    override func menu(for event: NSEvent) -> NSMenu? {
        sheet.commitEditing()
        window?.makeFirstResponder(sheet.cellsView)
        let column = column(atX: convert(event.locationInWindow, from: nil).x)
        if sheet.selection.kind != .columns || !sheet.isColumnSelected(column) {
            sheet.select(GridPosition(row: 0, column: column), kind: .columns)
        }
        return headerMenu(columns: true, cells: sheet.cellsView)
    }

    override func mouseDragged(with event: NSEvent) {
        guard sheet.selection.kind == .columns, !event.modifierFlags.contains(.command) else { return }
        let point = convert(event.locationInWindow, from: nil)
        sheet.select(GridPosition(row: 0, column: column(atX: point.x)), kind: .columns, extend: true)
    }

    private func resize(_ column: Int, from event: NSEvent) {
        let start = event.locationInWindow.x, width = sheet.width(of: column)
        while let next = window?.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]), next.type == .leftMouseDragged {
            sheet.setWidth(width + next.locationInWindow.x - start, of: column)
        }
    }

    override func scrollWheel(with event: NSEvent) { sheet.scrollView.scrollWheel(with: event) }
}

/// The row numbers. The header row is row 0, so the rows below it count from 1.
final class RowHeaderView: NSView {
    private unowned let sheet: SheetView

    init(sheet: SheetView) {
        self.sheet = sheet
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var isFlipped: Bool { true }

    private var offset: CGFloat { sheet.scrollView.contentView.bounds.minY }

    override func draw(_ dirtyRect: NSRect) {
        fillRect(bounds, GridColors.header)
        let height = sheet.style.rowHeight
        let frozen = sheet.frozenHeight
        let first = Int(floor((offset + frozen) / height)), last = Int((offset + bounds.height) / height)
        NSGraphicsContext.saveGraphicsState()
        NSRect(x: 0, y: frozen, width: bounds.width, height: max(0, bounds.height - frozen)).clip()
        for row in first...max(first, last) { drawRow(row, at: CGFloat(row) * height - offset) }
        NSGraphicsContext.restoreGraphicsState()
        if frozen > 0 {
            for row in 0..<sheet.frozenRows { drawRow(row, at: CGFloat(row) * height) }
        }
        fillRect(NSRect(x: bounds.width - 1, y: 0, width: 1, height: bounds.height), GridColors.line)
        if frozen > 0 { fillRect(NSRect(x: 0, y: frozen - 2, width: bounds.width, height: 2), GridColors.frozenLine) }
        if let drop = sheet.dropLine, drop.kind == .rows {
            let shift = frozen > 0 && drop.index <= sheet.frozenRows ? 0 : offset
            fillRect(NSRect(x: 0, y: max(CGFloat(drop.index) * height - shift - 2, 0), width: bounds.width, height: 3), .controlAccentColor)
        }
    }

    private func drawRow(_ row: Int, at y: CGFloat) {
        let rect = NSRect(x: 0, y: y, width: bounds.width, height: sheet.style.rowHeight)
        fillRect(rect, GridColors.header)
        if row >= 0 {
            if sheet.isRowSelected(row) { fillRect(rect, GridColors.headerSelected) }
            drawText(sheet.rowNumber(row).formatted(), in: rect, padding: sheet.style.padding, font: sheet.style.numberFont,
                     color: .secondaryLabelColor, alignment: .right)
        }
        fillRect(NSRect(x: 0, y: rect.maxY - 1, width: bounds.width, height: 1), GridColors.line)
    }

    private func row(of event: NSEvent) -> Int {
        let y = convert(event.locationInWindow, from: nil).y
        return max(0, Int(floor((y < sheet.frozenHeight ? y : y + offset) / sheet.style.rowHeight)))
    }

    override func mouseDown(with event: NSEvent) {
        sheet.commitEditing()
        window?.makeFirstResponder(sheet.cellsView)
        let row = row(of: event), extend = event.modifierFlags.contains(.shift)
        if event.modifierFlags.contains(.command) {
            sheet.toggle(row, kind: .rows)
            return
        }
        if !extend, sheet.selection.kind == .rows, sheet.isRowSelected(row), row < sheet.dataRows,
           sheet.trackMove(of: .rows, from: event) { return }
        sheet.select(GridPosition(row: row, column: 0), kind: .rows, extend: extend)
    }

    override func menu(for event: NSEvent) -> NSMenu? {
        sheet.commitEditing()
        window?.makeFirstResponder(sheet.cellsView)
        let row = row(of: event)
        if sheet.selection.kind != .rows || !sheet.isRowSelected(row) {
            sheet.select(GridPosition(row: row, column: 0), kind: .rows)
        }
        return headerMenu(columns: false, cells: sheet.cellsView)
    }

    override func mouseDragged(with event: NSEvent) {
        guard !event.modifierFlags.contains(.command) else { return }
        sheet.cellsView.autoscroll(with: event)
        sheet.select(GridPosition(row: row(of: event), column: 0), kind: .rows, extend: true)
    }

    override func scrollWheel(with event: NSEvent) { sheet.scrollView.scrollWheel(with: event) }
}

/// The corner: selects everything; shows the number of the header row.
final class CornerView: NSView {
    private unowned let sheet: SheetView

    init(sheet: SheetView) {
        self.sheet = sheet
        super.init(frame: .zero)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override var isFlipped: Bool { true }

    override func draw(_ dirtyRect: NSRect) {
        fillRect(bounds, GridColors.header)
        let height = sheet.style.rowHeight
        if sheet.headerOffset == 1 {
            drawText("0", in: NSRect(x: 0, y: height, width: bounds.width, height: height), padding: sheet.style.padding, font: sheet.style.numberFont,
                 color: .secondaryLabelColor, alignment: .right)
            fillRect(NSRect(x: 0, y: height - 1, width: bounds.width, height: 1), GridColors.line)
        }
        fillRect(NSRect(x: 0, y: bounds.height - 1, width: bounds.width, height: 1), GridColors.line)
        fillRect(NSRect(x: bounds.width - 1, y: 0, width: 1, height: bounds.height), GridColors.line)
    }

    override func mouseDown(with event: NSEvent) {
        sheet.commitEditing()
        window?.makeFirstResponder(sheet.cellsView)
        sheet.selectEverything()
    }
}
