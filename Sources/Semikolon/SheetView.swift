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

/// The colours of the grid, each for light and dark appearance. Header row and selection are shades of the
/// accent colour, frog green.
enum GridColors {
    private static func dynamic(_ light: Int, _ dark: Int) -> NSColor {
        NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255, green: CGFloat((hex >> 8) & 0xff) / 255,
                           blue: CGFloat(hex & 0xff) / 255, alpha: 1)
        }
    }
    static let background = dynamic(0xFFFFFF, 0x1E1E1E)
    static let stripe = dynamic(0xF3F4F1, 0x272729)
    static let line = dynamic(0xCDCDCD, 0x3D3D3F)
    static let header = dynamic(0xEBEBEB, 0x2C2C2E)
    static let headerSelected = dynamic(0xD2D2D2, 0x47474A)
    static let headerRow = dynamic(0xD6EFAE, 0x35501A)
    static let focus = dynamic(0xA5D65C, 0x598A1E)
    static let range = dynamic(0xE8F5D2, 0x2C3B1C)
    /// Row and column of the current cell: fainter than the selection.
    static let cursor = dynamic(0xF2F7E8, 0x252E1B)
    /// Found text, in the yellow that marks search results elsewhere.
    static let match = dynamic(0xFFEB7A, 0x6B5A12)
    /// A cell that holds something else than in the file, and the corner that marks it; new rows and columns.
    static let edited = dynamic(0xFFDDB0, 0x5E3F14)
    static let editedCorner = dynamic(0xE08A00, 0xFFA21F)
    static let added = dynamic(0xD3E6FA, 0x1F3A5C)
    /// The edge of the frozen rows and columns.
    static let frozenLine = dynamic(0x8E8E93, 0x8E8E93)
}

/// A position in the grid. Row 0 is the first row below the header row; the header row itself is -1.
struct GridPosition: Equatable {
    var row: Int
    var column: Int
}

struct GridSelection {
    enum Kind { case cells, rows, columns }
    var kind = Kind.cells
    var anchor = GridPosition(row: 0, column: 0)
    var focus = GridPosition(row: 0, column: 0)
    /// Rows or columns picked with ⌘-click besides the range from anchor to focus.
    var others = IndexSet()
}

/// The spreadsheet: column numbers and the frozen header row on top, row numbers on the left, the cells
/// in a scroll view. The grid always fills the view; cells beyond the data are empty and can be typed into.
final class SheetView: NSView, NSTextFieldDelegate {
    static let fillerWidth: CGFloat = 80

    private(set) var style: TableLook
    var columnLabels = ColumnLabels.preferred {
        didSet { redraw() }
    }
    private(set) weak var document: CSVDocument?
    var selectionChanged: (() -> Void)?
    /// A click on the symbol in a column's header; the rectangle is where the popover belongs.
    var columnTools: ((_ column: Int) -> Void)?
    /// Called after the content of the table changed in any way.
    var contentChanged: (() -> Void)?

    let scrollView = NSScrollView()
    private(set) lazy var cellsView = CellsView(sheet: self)
    private lazy var columnHeader = ColumnHeaderView(sheet: self)
    private lazy var rowHeader = RowHeaderView(sheet: self)
    private lazy var corner = CornerView(sheet: self)

    /// The widths of the document's columns, and the left edge of each one (one entry more).
    private var widths: [CGFloat] = []
    private var edges: [CGFloat] = [0]
    private(set) var selection = GridSelection()
    private var editor: NSTextField?
    private var editedPosition = GridPosition(row: 0, column: 0)
    /// The values of the edited column, gathered at the first keystroke, and the text typed so far.
    private var completion: CellCompletion?
    private var typed = ""

    override var isFlipped: Bool { true }

    init(document: CSVDocument, style: TableLook) {
        self.document = document
        self.style = style
        super.init(frame: NSRect(x: 0, y: 0, width: 900, height: 600))
        scrollView.hasVerticalScroller = true
        scrollView.hasHorizontalScroller = true
        scrollView.drawsBackground = false
        scrollView.automaticallyAdjustsContentInsets = false
        scrollView.documentView = cellsView
        scrollView.contentView.postsBoundsChangedNotifications = true
        scrollView.contentView.postsFrameChangedNotifications = true
        for view in [scrollView, columnHeader, rowHeader, corner] {
            view.clipsToBounds = true
            addSubview(view)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(scrolled), name: NSView.boundsDidChangeNotification,
                                               object: scrollView.contentView)
        NotificationCenter.default.addObserver(self, selector: #selector(clipResized), name: NSView.frameDidChangeNotification,
                                               object: scrollView.contentView)
        NotificationCenter.default.addObserver(self, selector: #selector(applyScrollBars),
                                               name: TableStyle.preferenceDidChange, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(systemScrollersChanged),
                                               name: NSScroller.preferredScrollerStyleDidChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(preferencesChanged),
                                               name: TableStyle.preferenceDidChange, object: nil)
        applyScrollBars()
    }

    /// Preferences that change no measure, such as the shading of rows, only need drawing.
    @objc private func preferencesChanged() { redraw() }

    @objc private func applyScrollBars() {
        let style = ScrollBars.preferred.scrollerStyle
        guard scrollView.scrollerStyle != style else { return }
        scrollView.scrollerStyle = style
        needsLayout = true
    }

    /// AppKit hands the new system style to every scroll view; ours is set again after that.
    @objc private func systemScrollersChanged() {
        DispatchQueue.main.async { [weak self] in self?.applyScrollBars() }
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    // MARK: Geometry

    /// The number cell of a column, in the view that draws it.
    func headerAnchor(of column: Int) -> (view: NSView, rect: NSRect) {
        let shift = frozenWidth > 0 && column < frozenColumns ? 0 : origin.x
        return (columnHeader, NSRect(x: left(of: column) - shift, y: 0, width: width(of: column), height: style.rowHeight))
    }

    // MARK: Frozen rows and columns

    /// How many columns from the left and shown rows from the top stay in place while scrolling.
    var frozenColumns = 0 {
        didSet { if frozenColumns != oldValue { frozenChanged() } }
    }
    var frozenRows = 0 {
        didSet { if frozenRows != oldValue { frozenChanged() } }
    }

    private func frozenChanged() {
        redraw()
        positionEditor()
        window?.invalidateCursorRects(for: columnHeader)
    }

    private var origin: NSPoint { scrollView.contentView.bounds.origin }

    /// Nothing is frozen that would leave no room to scroll in.
    var frozenWidth: CGFloat {
        guard frozenColumns > 0 else { return 0 }
        let width = left(of: frozenColumns)
        return width < scrollView.contentView.bounds.width - 80 ? width : 0
    }

    var frozenHeight: CGFloat {
        let height = CGFloat(frozenRows) * style.rowHeight
        return height < scrollView.contentView.bounds.height - 2 * style.rowHeight ? height : 0
    }

    /// The column at a place in the cells' coordinates, where frozen ones lie over the others.
    func column(atCellsX x: CGFloat) -> Int {
        let seen = x - origin.x
        return column(at: max(0, seen >= 0 && seen < frozenWidth ? seen : x))
    }

    func row(atCellsY y: CGFloat) -> Int {
        let seen = y - origin.y
        return Int(floor((seen >= 0 && seen < frozenHeight ? seen : y) / style.rowHeight))
    }

    /// Where a cell is to be seen, in the cells' coordinates.
    func drawnRect(of position: GridPosition) -> NSRect {
        var rect = rect(of: position)
        if frozenWidth > 0, position.column < frozenColumns { rect.origin.x += origin.x }
        if frozenHeight > 0, position.row >= 0, position.row < frozenRows { rect.origin.y += origin.y }
        return rect
    }

    /// Scrolls a cell into sight, beside the frozen ones.
    private func reveal(_ position: GridPosition) {
        var rect = rect(of: position)
        if frozenWidth > 0, position.column < frozenColumns {
            rect.origin.x = origin.x
        } else {
            rect.origin.x -= frozenWidth
            rect.size.width += frozenWidth
        }
        if frozenHeight > 0, position.row < frozenRows {
            rect.origin.y = origin.y
        } else {
            rect.origin.y -= frozenHeight
            rect.size.height += frozenHeight
        }
        cellsView.scrollToVisible(rect)
    }

    /// Freezes everything up to the end of the selection.
    func freezeColumns() {
        guard let last = selectedColumns.last else { return NSSound.beep() }
        scrollView.contentView.scroll(to: NSPoint(x: 0, y: origin.y))
        scrollView.reflectScrolledClipView(scrollView.contentView)
        frozenColumns = last + 1
    }

    func freezeRows() {
        guard let last = selectedRecords.last.flatMap(row(ofRecord:)) else { return NSSound.beep() }
        scrollView.contentView.scroll(to: NSPoint(x: origin.x, y: 0))
        scrollView.reflectScrolledClipView(scrollView.contentView)
        frozenRows = last + 1
    }

    func unfreeze() {
        frozenColumns = 0
        frozenRows = 0
    }

    // MARK: Hidden columns

    private(set) var hiddenColumns = IndexSet()

    func isHidden(_ column: Int) -> Bool { hiddenColumns.contains(column) }

    /// Hides the selected columns; at least one stays.
    func hideSelectedColumns() {
        commitEditing()
        let hidden = hiddenColumns.union(selectedColumns)
        guard hidden.count < dataColumns else { return NSSound.beep() }
        setHidden(hidden)
    }

    func showAllColumns() { setHidden([]) }

    private func setHidden(_ hidden: IndexSet) {
        hiddenColumns = hidden
        updateEdges()
        var column = 0
        while isHidden(column) { column += 1 }
        selection = GridSelection(kind: .cells, anchor: GridPosition(row: 0, column: column),
                                  focus: GridPosition(row: 0, column: column))
        sizeCells()
        window?.invalidateCursorRects(for: columnHeader)
        selectionChanged?()
        contentChanged?()
    }

    /// What can be seen, as records and columns of the document, the header row included.
    var visibleRecords: [Int] { Array(0..<headerOffset) + (shown ?? Array(headerOffset..<headerOffset + totalRows)) }
    var visibleColumns: [Int] { (0..<dataColumns).filter { !isHidden($0) } }

    // MARK: Filter

    private(set) var filter: RowFilter?
    /// The records shown below the header row, in order; nil while nothing is filtered.
    private var shown: [Int]?

    var isFiltered: Bool { shown != nil }

    /// How many records there are below the header row, filtered or not.
    var totalRows: Int { max(0, (document?.rows.count ?? 0) - headerOffset) }

    /// The document's record in a row of the grid; rows beyond the shown ones are new records at the end.
    func record(ofRow row: Int) -> Int {
        guard let shown, row >= 0 else { return row + headerOffset }
        return row < shown.count ? shown[row] : (document?.rows.count ?? 0) + row - shown.count
    }

    private func row(ofRecord record: Int) -> Int? {
        guard let shown else { return record - headerOffset }
        return shown.firstIndex(of: record)
    }

    /// Selects and scrolls to a cell of the data; false if the filter hides its row.
    @discardableResult
    func show(record: Int, column: Int) -> Bool {
        guard let document, record < document.rows.count, let row = record < headerOffset ? -1 : row(ofRecord: record)
        else { return false }
        select(GridPosition(row: row, column: min(column, max(0, document.columnCount - 1))))
        return true
    }

    /// The number of a row as if nothing were filtered.
    func rowNumber(_ row: Int) -> Int { record(ofRow: row) - headerOffset + 1 }

    /// Shows the records that pass. Which ones is decided now: editing a cell later does not make
    /// its row vanish.
    func setFilter(_ new: RowFilter?) {
        commitEditing()
        filter = new
        let records = document.flatMap { new?.records(of: $0.rows, from: headerOffset) }
        guard records != shown else { return }
        shown = records
        selection = GridSelection(kind: .cells, anchor: GridPosition(row: 0, column: selection.anchor.column),
                                  focus: GridPosition(row: 0, column: selection.anchor.column))
        needsLayout = true
        layoutSubtreeIfNeeded()
        scrollView.contentView.scroll(to: NSPoint(x: scrollView.contentView.bounds.minX, y: 0))
        scrollView.reflectScrolledClipView(scrollView.contentView)
        redraw()
        selectionChanged?()
        contentChanged?()
    }

    /// 1 with a header row: the first record is then not one of the scrolling rows.
    var headerOffset: Int { document?.hasHeaderRow == true ? 1 : 0 }
    var dataRows: Int { shown?.count ?? totalRows }
    var dataColumns: Int { document?.columnCount ?? 0 }

    func text(at position: GridPosition) -> String {
        document?.cell(row: record(ofRow: position.row), column: position.column) ?? ""
    }

    func width(of column: Int) -> CGFloat {
        column < widths.count ? isHidden(column) ? 0 : widths[column] : Self.fillerWidth
    }

    func left(of column: Int) -> CGFloat {
        column < edges.count ? edges[column] : edges[edges.count - 1] + CGFloat(column - widths.count) * Self.fillerWidth
    }

    func column(at x: CGFloat) -> Int {
        let end = edges[edges.count - 1]
        if x >= end { return widths.count + Int((x - end) / Self.fillerWidth) }
        var low = 0, high = widths.count - 1
        while low < high {
            let middle = (low + high + 1) / 2
            if edges[middle] <= x { low = middle } else { high = middle - 1 }
        }
        return low
    }

    func rect(of position: GridPosition) -> NSRect {
        NSRect(x: left(of: position.column), y: CGFloat(max(position.row, 0)) * style.rowHeight,
               width: width(of: position.column), height: style.rowHeight)
    }

    private var rowHeaderWidth: CGFloat {
        // The widest number as it is written, with its separators; 8 stands for any digit.
        let widest = String(max(totalRows, rowsToCover).formatted().map { $0.isNumber ? "8" : $0 })
        let width = (widest as NSString).size(withAttributes: [.font: style.numberFont]).width
        return max(30, ceil(width) + 2 * style.padding + 6)
    }

    private var rowsToCover: Int { Int(cellsView.frame.height / style.rowHeight) + 1 }
    private var columnHeaderHeight: CGFloat { style.rowHeight * CGFloat(1 + headerOffset) + 1 }

    override func layout() {
        super.layout()
        let left = rowHeaderWidth, top = columnHeaderHeight
        corner.frame = NSRect(x: 0, y: 0, width: left, height: top)
        columnHeader.frame = NSRect(x: left, y: 0, width: max(0, bounds.width - left), height: top)
        scrollView.frame = NSRect(x: left, y: top, width: max(0, bounds.width - left), height: max(0, bounds.height - top))
        // The row numbers end where the cells do, above a scroll bar that stays.
        scrollView.tile()
        rowHeader.frame = NSRect(x: 0, y: top, width: left, height: scrollView.contentView.frame.height)
        needsDisplay = true
        sizeCells()
    }

    /// What shows below the row numbers, beside a scroll bar that stays.
    override func draw(_ dirtyRect: NSRect) {
        GridColors.header.setFill()
        NSRect(x: 0, y: rowHeader.frame.maxY, width: rowHeader.frame.width, height: max(0, bounds.height - rowHeader.frame.maxY)).fill()
    }

    /// Large enough for the data plus one free row and column, and at least as large as what is visible.
    private func sizeCells() {
        let visible = scrollView.contentView.bounds.size
        let size = NSSize(width: max(left(of: widths.count + 1), visible.width),
                          height: max(CGFloat(dataRows + 1) * style.rowHeight, visible.height))
        if cellsView.frame.size != size { cellsView.setFrameSize(size) }
        redraw()
    }

    @objc private func scrolled() {
        redrawHeaders()
        // Frozen cells are drawn where the view stands, so all of it is drawn anew.
        if frozenColumns > 0 || frozenRows > 0 {
            cellsView.needsDisplay = true
            positionEditor()
            window?.invalidateCursorRects(for: columnHeader)
        }
    }
    @objc private func clipResized() { sizeCells() }

    private func redrawHeaders() {
        columnHeader.needsDisplay = true
        rowHeader.needsDisplay = true
        corner.needsDisplay = true
    }

    func redraw() {
        cellsView.needsDisplay = true
        redrawHeaders()
    }

    // MARK: Column widths

    private func fittingWidth(_ column: Int) -> CGFloat {
        guard let document else { return Self.fillerWidth }
        var widest: CGFloat = 0
        if headerOffset == 1 {
            widest = (document.cell(row: 0, column: column) as NSString).size(withAttributes: [.font: style.headerFont]).width
        }
        for row in document.rows.dropFirst(headerOffset).prefix(300) where column < row.count {
            widest = max(widest, (row[column] as NSString).size(withAttributes: [.font: style.font]).width)
        }
        if widest == 0 { return Self.fillerWidth }
        return min(max(ceil(widest) + style.fitExtra, 40), 480)
    }

    private func updateEdges() {
        edges = [0]
        for column in widths.indices { edges.append(edges[edges.count - 1] + width(of: column)) }
    }

    func setWidth(_ width: CGFloat, of column: Int) {
        guard column < widths.count else { return }
        widths[column] = max(24, width)
        updateEdges()
        sizeCells()
        positionEditor()
    }

    func fitColumn(_ column: Int) { setWidth(fittingWidth(column), of: column) }

    /// Widths follow the size of the type, also those set by hand, and the top row stays in place.
    func setStyle(_ new: TableLook) {
        guard new != style else { return }
        commitEditing()
        let old = style
        let clip = scrollView.contentView
        let topRow = clip.bounds.minY / old.rowHeight
        style = new
        let ratio = new.sampleWidth / old.sampleWidth
        widths = widths.map { max(24, round(($0 - old.fitExtra) * ratio + new.fitExtra)) }
        updateEdges()
        needsLayout = true
        layoutSubtreeIfNeeded()
        clip.scroll(to: NSPoint(x: clip.bounds.minX, y: topRow * new.rowHeight))
        scrollView.reflectScrolledClipView(clip)
        redraw()
        window?.invalidateCursorRects(for: columnHeader)
    }

    // MARK: Remembering

    /// The part of the view that belongs to the grid.
    var fileView: FileView {
        FileView(widths: widths.map(Double.init), sample: Double(style.sampleWidth), hidden: Array(hiddenColumns),
                 frozenColumns: frozenColumns, frozenRows: frozenRows)
    }

    /// Widths are only taken over while the file still has as many columns.
    func restore(_ view: FileView) {
        frozenColumns = view.frozenColumns
        frozenRows = view.frozenRows
        guard view.widths.count == dataColumns, view.sample > 0 else { return }
        let ratio = style.sampleWidth / CGFloat(view.sample)
        widths = view.widths.map { max(24, abs(ratio - 1) < 0.001 ? CGFloat($0) : round((CGFloat($0) - style.fitExtra) * ratio + style.fitExtra)) }
        hiddenColumns = IndexSet(view.hidden.filter { $0 < dataColumns })
        if hiddenColumns.count >= dataColumns { hiddenColumns = [] }
        updateEdges()
        var column = 0
        while isHidden(column) { column += 1 }
        selection = GridSelection(kind: .cells, anchor: GridPosition(row: 0, column: column),
                                  focus: GridPosition(row: 0, column: column))
        needsLayout = true
        layoutSubtreeIfNeeded()
        sizeCells()
        selectionChanged?()
    }

    // MARK: Changes to the data

    /// After opening or reverting: all widths anew, the first cell selected.
    func reload() {
        cancelEditing()
        shown = document.flatMap { filter?.records(of: $0.rows, from: headerOffset) }
        hiddenColumns = []
        unfreeze()
        widths = (0..<dataColumns).map(fittingWidth)
        updateEdges()
        selection = GridSelection()
        needsLayout = true
        layoutSubtreeIfNeeded()
        redraw()
        selectionChanged?()
    }

    /// After rows or columns came, went or were restored; keeps the widths of the columns that stayed.
    func structureChanged(columns: CSVDocument.IndexChange, records: CSVDocument.IndexChange, select: CSVDocument.Selection?) {
        cancelEditing()
        // The filtered rows stay the same ones; new records are shown.
        if let shown {
            self.shown = Array(records.apply(to: IndexSet(shown), addingNew: true).filteredIndexSet { $0 >= headerOffset })
        }
        switch columns {
        case .none:
            break
        case .replaced(let removed, let inserted):
            for index in removed.reversed() where index < widths.count { widths.remove(at: index) }
            for index in inserted where index <= widths.count { widths.insert(Self.fillerWidth, at: index) }
        case .reordered(let order):
            widths = order.map { $0 < widths.count ? widths[$0] : Self.fillerWidth }
        }
        while widths.count < dataColumns { widths.append(Self.fillerWidth) }
        if widths.count > dataColumns { widths.removeLast(widths.count - dataColumns) }
        if case .replaced(_, let inserted) = columns {
            for index in inserted where index < widths.count { widths[index] = fittingWidth(index) }
        }
        hiddenColumns = columns.apply(to: hiddenColumns, addingNew: false)
        updateEdges()
        switch select {
        case .rows(let records)?:
            if let first = records.first.flatMap(row(ofRecord:)), let last = records.last.flatMap(row(ofRecord:)) {
                selection = GridSelection(kind: .rows, anchor: GridPosition(row: first, column: 0),
                                          focus: GridPosition(row: last, column: 0))
            }
        case .columns(let indexes)?:
            if let first = indexes.first, let last = indexes.last {
                selection = GridSelection(kind: .columns, anchor: GridPosition(row: 0, column: first),
                                          focus: GridPosition(row: 0, column: last))
            }
        case .cells(let records, let columns)?:
            if let first = row(ofRecord: records.lowerBound), let last = row(ofRecord: records.upperBound) {
                selection = GridSelection(kind: .cells, anchor: GridPosition(row: first, column: columns.lowerBound),
                                          focus: GridPosition(row: last, column: columns.upperBound))
            }
        case nil:
            // Rows or columns picked one by one no longer mean the same after a change.
            selection.others = []
        }
        needsLayout = true
        layoutSubtreeIfNeeded()
        if select != nil { reveal(selection.anchor) }
        redraw()
        selectionChanged?()
        contentChanged?()
    }

    func cellChanged() {
        redraw()
        selectionChanged?()
        contentChanged?()
    }

    // MARK: Selection

    var selectedRowRange: ClosedRange<Int> {
        if selection.kind == .columns { return -headerOffset...max(dataRows - 1, -headerOffset) }
        return min(selection.anchor.row, selection.focus.row)...max(selection.anchor.row, selection.focus.row)
    }

    var selectedColumnRange: ClosedRange<Int> {
        if selection.kind == .rows { return 0...max(dataColumns - 1, 0) }
        return min(selection.anchor.column, selection.focus.column)...max(selection.anchor.column, selection.focus.column)
    }

    func isRowSelected(_ row: Int) -> Bool {
        selectedRowRange.contains(row) || (selection.kind == .rows && row >= 0 && selection.others.contains(row))
    }

    func isColumnSelected(_ column: Int) -> Bool {
        selectedColumnRange.contains(column) || (selection.kind == .columns && selection.others.contains(column))
    }

    /// Everything selected as record indexes, also what lies beyond the data.
    var selectionRecords: IndexSet {
        let range = selectedRowRange
        var records = IndexSet()
        if shown == nil {
            records.insert(integersIn: range.lowerBound + headerOffset...range.upperBound + headerOffset)
        } else {
            for row in range { records.insert(record(ofRow: row)) }
        }
        if selection.kind == .rows {
            for row in selection.others { records.insert(record(ofRow: row)) }
        }
        return records
    }

    var selectionColumns: IndexSet {
        let range = selectedColumnRange
        var columns = IndexSet(integersIn: range.lowerBound...range.upperBound)
        if selection.kind == .columns { columns.formUnion(selection.others) }
        return columns.subtracting(hiddenColumns)
    }

    /// The records and columns the selection covers, the header row included, for putting cells back.
    var restorableSelection: (records: [Int], columns: [Int]) {
        let records = document?.rows.count ?? 0
        return (Array(selectionRecords.filteredIndexSet { $0 < records }), Array(selectionColumns.filteredIndexSet { $0 < dataColumns }))
    }

    /// How the cell differs from the file, if changes are marked.
    func change(at position: GridPosition) -> Changes.Kind? {
        guard TableStyle.highlightsChanges, position.row < dataRows, position.column < dataColumns else { return nil }
        return document?.change(row: record(ofRow: position.row), column: position.column)
    }

    var selectedCellCount: Int {
        let rows = selection.kind == .rows ? IndexSet(integersIn: max(selectedRowRange.lowerBound, 0)...max(selectedRowRange.upperBound, 0)).union(selection.others).count
            : selectedRowRange.count
        return rows * selectionColumns.count
    }

    /// The selected rows that exist in the data, as record indexes; none while whole columns are selected.
    var selectedRecords: IndexSet {
        guard selection.kind != .columns else { return [] }
        // The header row is not one of them.
        return selectionRecords.filteredIndexSet { $0 >= headerOffset && $0 < totalRows + headerOffset }
    }

    /// The selected columns that exist in the data; none while whole rows are selected.
    var selectedColumns: IndexSet {
        guard selection.kind != .rows else { return [] }
        return selectionColumns.filteredIndexSet { $0 < dataColumns }
    }

    func select(_ position: GridPosition, kind: GridSelection.Kind = .cells, extend: Bool = false, scroll: Bool = true) {
        let position = GridPosition(row: max(position.row, -headerOffset), column: max(position.column, 0))
        if extend, selection.kind == kind {
            // ⇧ changes the range and leaves what was picked one by one.
            selection.focus = position
        } else {
            selection = GridSelection(kind: kind, anchor: position, focus: position)
        }
        if scroll, kind == .cells { reveal(position) }
        redraw()
        selectionChanged?()
    }

    /// ⌘-click on a row or column header: adds it to the selection or takes it out.
    func toggle(_ index: Int, kind: GridSelection.Kind) {
        var picked = IndexSet()
        if selection.kind == kind {
            picked = selection.others
            let range = kind == .rows ? selectedRowRange : selectedColumnRange
            picked.insert(integersIn: max(range.lowerBound, 0)...max(range.upperBound, 0))
        }
        if picked.contains(index) {
            // The last one stays selected.
            guard picked.count > 1 else { return }
            picked.remove(index)
        } else {
            picked.insert(index)
        }
        guard let last = picked.contains(index) ? index : picked.last else { return }
        picked.remove(last)
        let position = kind == .rows ? GridPosition(row: last, column: 0) : GridPosition(row: 0, column: last)
        selection = GridSelection(kind: kind, anchor: position, focus: position, others: picked)
        redraw()
        selectionChanged?()
    }

    func selectEverything() {
        selection = GridSelection(kind: .cells, anchor: GridPosition(row: -headerOffset, column: 0),
                                  focus: GridPosition(row: max(dataRows - 1, 0), column: max(dataColumns - 1, 0)))
        redraw()
        selectionChanged?()
    }

    func move(rows: Int, columns: Int, extend: Bool = false) {
        let from = selection.focus
        var column = from.column + columns
        // Past the hidden ones; to the left there may be none further.
        while column >= 0, isHidden(column) { column += columns < 0 ? -1 : 1 }
        if column < 0 { column = from.column }
        select(GridPosition(row: from.row + rows, column: column), extend: extend)
    }

    func clearSelection() {
        document?.clear(records: selectionRecords, columns: selectionColumns)
    }

    // MARK: Dragging rows and columns

    /// Where rows or columns that are being dragged would land: before the item with this index.
    struct DropLine: Equatable {
        var kind: GridSelection.Kind
        var index: Int
    }

    private(set) var dropLine: DropLine? {
        didSet { if dropLine != oldValue { redraw() } }
    }

    /// Follows the pointer after a press on a selected row or column header and moves the selection
    /// there. False if the pointer never moved: then it was a click.
    func trackMove(of kind: GridSelection.Kind, from start: NSEvent) -> Bool {
        // Among filtered rows there is no telling where a row would land.
        if kind == .rows, isFiltered { return false }
        var dragging = false
        while let event = window?.nextEvent(matching: [.leftMouseDragged, .leftMouseUp]) {
            if event.type == .leftMouseUp { break }
            let distance = hypot(event.locationInWindow.x - start.locationInWindow.x,
                                 event.locationInWindow.y - start.locationInWindow.y)
            guard dragging || distance > 4 else { continue }
            dragging = true
            scroll(toward: event.locationInWindow, horizontally: kind == .columns)
            let point = cellsView.convert(event.locationInWindow, from: nil)
            if kind == .rows {
                let row = row(atCellsY: point.y + style.rowHeight / 2)
                dropLine = DropLine(kind: kind, index: min(max(row, 0), dataRows))
            } else {
                let column = column(atCellsX: point.x)
                let cell = drawnRect(of: GridPosition(row: 0, column: column))
                let after = point.x > cell.midX
                dropLine = DropLine(kind: kind, index: min(max(after ? column + 1 : column, 0), dataColumns))
            }
        }
        if let drop = dropLine {
            dropLine = nil
            if drop.kind == .rows {
                document?.moveRows(selectedRecords, to: drop.index + headerOffset)
            } else {
                document?.moveColumns(selectedColumns, to: drop.index)
            }
        }
        return dragging
    }

    /// Scrolls along one axis while the pointer is outside the cells.
    private func scroll(toward location: NSPoint, horizontally: Bool) {
        let clip = scrollView.contentView
        let point = clip.convert(location, from: nil)
        var origin = clip.bounds.origin
        if horizontally {
            let beyond = min(point.x - clip.bounds.minX, 0) + max(point.x - clip.bounds.maxX, 0)
            origin.x = min(max(origin.x + beyond, 0), max(cellsView.frame.width - clip.bounds.width, 0))
        } else {
            let beyond = min(point.y - clip.bounds.minY, 0) + max(point.y - clip.bounds.maxY, 0)
            origin.y = min(max(origin.y + beyond, 0), max(cellsView.frame.height - clip.bounds.height, 0))
        }
        guard origin != clip.bounds.origin else { return }
        clip.scroll(to: origin)
        scrollView.reflectScrolledClipView(clip)
    }

    // MARK: Sorting

    private var lastSort: (column: Int, ascending: Bool)?

    func sort(by column: Int, ascending: Bool) {
        guard column < dataColumns else { return }
        commitEditing()
        lastSort = (column, ascending)
        guard let document, let values = document.sortValues(of: column) else { return }
        let finish = { [weak self] (order: [Int]) in
            document.sort(inOrder: order)
            self?.select(GridPosition(row: 0, column: column), kind: .columns)
        }
        // A large table is sorted to the side, with a sheet over the window meanwhile.
        guard values.count > 100_000, let window else { return finish(CellValue.order(of: values, ascending: ascending)) }
        let panel = ProgressPanel(String(localized: "Sortieren …"))
        panel.begin(on: window)
        DispatchQueue.global(qos: .userInitiated).async {
            let order = CellValue.order(of: values, ascending: ascending)
            DispatchQueue.main.async {
                panel.close()
                finish(order)
            }
        }
    }

    /// Ascending first, the other way round when the same column was sorted last.
    func toggleSort(by column: Int) {
        sort(by: column, ascending: !(lastSort?.column == column && lastSort?.ascending == true))
    }

    // MARK: Search

    /// What the cells are marked for, and the columns searched; nil means all.
    var search: SearchQuery? {
        didSet { redraw() }
    }
    var searchColumns: IndexSet? {
        didSet { redraw() }
    }

    func isMatch(_ position: GridPosition) -> Bool {
        guard let search, position.row >= 0, position.row < dataRows, position.column < dataColumns, !isHidden(position.column),
              searchColumns?.contains(position.column) != false else { return false }
        return search.matches(text(at: position))
    }

    /// All matching cells, row by row. The rows are shared out among the processor's cores.
    func matches() -> [GridPosition] {
        guard let search, let rows = document?.rows else { return [] }
        let records = shown, first = headerOffset, count = dataRows
        let columns = (0..<dataColumns).filter { !isHidden($0) && searchColumns?.contains($0) != false }
        guard count > 0, !columns.isEmpty else { return [] }

        let parts = min(count, ProcessInfo.processInfo.activeProcessorCount * 4)
        var found = [[GridPosition]](repeating: [], count: parts)
        found.withUnsafeMutableBufferPointer { results in
            // Each part writes its own element only.
            nonisolated(unsafe) let results = results
            DispatchQueue.concurrentPerform(iterations: parts) { part in
                var own: [GridPosition] = []
                for row in count * part / parts..<count * (part + 1) / parts {
                    let record = records.map { $0[row] } ?? row + first
                    guard record < rows.count else { continue }
                    let values = rows[record]
                    for column in columns where column < values.count && search.matches(values[column]) {
                        own.append(GridPosition(row: row, column: column))
                    }
                }
                results[part] = own
            }
        }
        return Array(found.joined())
    }

    /// Writes new values into cells of the grid, as one undo step.
    func write(_ values: [(position: GridPosition, value: String)], actionName: String) {
        document?.write(values.map { (record(ofRow: $0.position.row), $0.position.column, $0.value) }, actionName: actionName)
    }

    // MARK: Clipboard

    func copySelection() {
        Clipboard.write(selectionBlock(), delimiter: document?.copyDelimiter ?? CSV.tab)
    }

    /// The selected cells; rows or columns picked one by one come out side by side.
    func selectionBlock() -> [[String]] {
        let columns = selectionColumns
        return selectionRecords.map { record in columns.map { document?.cell(row: record, column: $0) ?? "" } }
    }

    /// The rows of the file (the header row included) and the columns a script reads; nil for nothing.
    func scriptCells(for input: UserScript.Input) -> (records: [Int], columns: [Int])? {
        guard let document else { return nil }
        let every = Array(0..<document.columnCount)
        switch input {
        case .none: return nil
        case .selection: return (Array(selectionRecords), Array(selectionColumns))
        case .rows: return (Array(selectionRecords), every)
        case .columns: return (Array(0..<document.rows.count), Array(selectionColumns))
        case .table: return (Array(0..<document.rows.count), every)
        case .visible:
            // As they are shown: filtered and sorted, the header row first.
            let header = headerOffset > 0 ? [0] : []
            return (header + (0..<dataRows).map { record(ofRow: $0) }, every)
        }
    }

    /// What a script gets to read; nil for nothing.
    func scriptBlock(for input: UserScript.Input) -> [[String]]? {
        guard let document, let cells = scriptCells(for: input) else { return nil }
        return cells.records.map { record in cells.columns.map { document.cell(row: record, column: $0) } }
    }

    /// Writes what a script returned where its input came from, from the top left on; the table grows
    /// as far as needed, and what lies beyond stays as it was.
    func placeScriptResult(_ block: [[String]], input: UserScript.Input, actionName: String) {
        let width = block.map(\.count).max() ?? 0
        guard width > 0, let document else { return }
        var records: [Int]
        var columns: [Int] = []
        switch input {
        case .table, .rows, .visible, .columns:
            // Row by row as they were read; what comes after the last of them is added at the end.
            let source = scriptCells(for: input)?.records ?? []
            records = block.indices.map { $0 < source.count ? source[$0] : document.rows.count + $0 - source.count }
            if input == .columns {
                let chosen = Array(selectionColumns)
                columns = Array(chosen.prefix(width))
                var next = (chosen.last ?? -1) + 1
                while columns.count < width { columns.append(next); next += 1 }
            } else {
                columns = Array(0..<width)
            }
        case .selection, .none:
            let top = selectedRowRange.lowerBound
            records = block.indices.map { record(ofRow: top + $0) }
            var column = selectionColumns.first ?? 0
            while columns.count < width {
                if !isHidden(column) { columns.append(column) }
                column += 1
            }
        }
        document.paste(block, records: records, columns: columns, actionName: actionName)
    }

    /// Puts what a script returned into new columns, row by row as the input was read: after the last
    /// selected column, or at the end of the table if the script read rows or all of it. One undo step.
    func insertScriptColumns(_ block: [[String]], input: UserScript.Input, actionName: String) {
        let width = block.map(\.count).max() ?? 0
        guard width > 0, let document else { return }
        let source = scriptCells(for: input)?.records ?? Array(0..<document.rows.count)
        let index = (input == .selection || input == .columns) ? (selectionColumns.last ?? document.columnCount - 1) + 1 : document.columnCount
        let records = Array(source.prefix(block.count))
        let manager = document.undoManager
        manager?.beginUndoGrouping()
        document.insertColumns(at: index, count: width)
        document.paste(Array(block.prefix(records.count)), records: records, columns: Array(index..<index + width), actionName: actionName)
        manager?.setActionName(actionName)
        manager?.endUndoGrouping()
    }

    func copySelection(as format: TableFormat) {
        let columns = selectionColumns
        func cells(_ record: Int) -> [String] { columns.map { document?.cell(row: record, column: $0) ?? "" } }
        let records = selectionRecords
        // The header row goes along, selected or not.
        let header = headerOffset > 0 ? cells(0) : nil
        Clipboard.write(records.map(cells), as: format, header: header,
                        rows: records.filter { $0 >= headerOffset }.map(cells))
    }

    func cutSelection() {
        copySelection()
        clearSelection()
    }

    func paste() {
        guard let block = Clipboard.read() else { return }
        if block.count == 1, block[0].count == 1 {
            document?.paste(block, records: Array(selectionRecords), columns: Array(selectionColumns))
        } else {
            // From the top left of the selection on, down the rows as they are shown.
            let top = selectedRowRange.lowerBound, left = selectionColumns.first ?? 0
            let width = block.map(\.count).max() ?? 0
            var columns: [Int] = []
            var column = left
            while columns.count < width {
                if !isHidden(column) { columns.append(column) }
                column += 1
            }
            document?.paste(block, records: block.indices.map { record(ofRow: top + $0) }, columns: columns)
        }
    }

    // MARK: Editing

    var isEditing: Bool { editor != nil }

    /// Opens the editor on a cell; `text` replaces the content, nil keeps it.
    func beginEditing(_ position: GridPosition, replacingWith text: String? = nil) {
        commitEditing()
        guard document?.allowsEditing != false else { return }
        select(position)
        editedPosition = selection.focus
        let field = NSTextField(string: text ?? self.text(at: editedPosition))
        field.font = editedPosition.row < 0 ? style.headerFont : style.font
        field.isBordered = false
        field.drawsBackground = true
        field.backgroundColor = GridColors.background
        field.focusRingType = .exterior
        field.cell?.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.delegate = self
        editor = field
        completion = nil
        typed = field.stringValue
        (editedPosition.row < 0 ? columnHeader as NSView : cellsView).addSubview(field)
        positionEditor()
        window?.makeFirstResponder(field)
        field.currentEditor()?.selectedRange = NSRange(location: field.stringValue.utf16.count, length: 0)
    }

    private func positionEditor() {
        guard let editor else { return }
        var frame = drawnRect(of: editedPosition)
        if editedPosition.row < 0 {
            frame.origin = NSPoint(x: frame.minX - origin.x, y: style.rowHeight)
        }
        // The field draws its text a little inset by itself.
        let inset = style.padding - 4
        let height = ceil(style.font.ascender - style.font.descender) + 2
        editor.frame = NSRect(x: frame.minX + inset, y: frame.minY + floor((frame.height - height) / 2),
                              width: max(frame.width - 1 - inset, 60), height: height)
    }

    private func closeEditor() {
        guard let field = editor else { return }
        editor = nil
        let hadFocus = field.currentEditor() != nil
        field.removeFromSuperview()
        if hadFocus { window?.makeFirstResponder(cellsView) }
    }

    func commitEditing() {
        guard let field = editor else { return }
        let value = field.stringValue, position = editedPosition
        closeEditor()
        document?.setCell(row: record(ofRow: position.row), column: position.column, to: value)
    }

    func cancelEditing() { closeEditor() }

    /// Adds the rest of a known value behind what is typed, selected, so that typing on replaces it.
    func controlTextDidChange(_ notification: Notification) {
        guard let field = notification.object as? NSTextField, field === editor, editedPosition.row >= 0,
              CellCompletion.isOn, let document, let text = field.currentEditor() as? NSTextView,
              !text.hasMarkedText() else { return }
        let value = text.string
        // Only when the text grew at its end: deleting must not bring the suggestion back.
        let grew = value.count > typed.count && value.hasPrefix(typed)
            && text.selectedRange() == NSRange(location: value.utf16.count, length: 0)
        typed = value
        guard grew else { return }
        if completion == nil {
            let column = editedPosition.column, edited = record(ofRow: editedPosition.row)
            completion = CellCompletion(document.rows.indices.dropFirst(headerOffset).lazy
                .filter { $0 != edited }.map { document.cell(row: $0, column: column) })
        }
        guard let rest = completion?.rest(after: value) else { return }
        text.string = value + rest
        text.setSelectedRange(NSRange(location: value.utf16.count, length: rest.utf16.count))
    }

    func controlTextDidEndEditing(_ notification: Notification) {
        if notification.object as? NSTextField === editor { commitEditing() }
    }

    func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
        switch selector {
        case #selector(insertNewline(_:)): commitEditing(); move(rows: 1, columns: 0)
        case #selector(insertTab(_:)): commitEditing(); move(rows: 0, columns: 1)
        case #selector(insertBacktab(_:)): commitEditing(); move(rows: 0, columns: -1)
        case #selector(cancelOperation(_:)): cancelEditing()
        default: return false
        }
        return true
    }
}
