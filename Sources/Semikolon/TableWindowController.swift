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
import UniformTypeIdentifiers

/// The window of one document: the grid with the status bar below it.
final class TableWindowController: NSWindowController, NSMenuItemValidation {
    var sheet: SheetView?
    private let statusBar = StatusBar()
    private let searchBar = SearchBar()
    private let filterBar = FilterBar()
    private var matches: [GridPosition] = []
    /// Chosen in the View menu for this window; nil follows the preference.
    private var chosenStyle: TableStyle?

    private var style: TableStyle { chosenStyle ?? .preferred }
    /// Chosen in the View menu for this window; nil follows the preference.
    private var chosenLabels: ColumnLabels?
    private var columnLabels: ColumnLabels { chosenLabels ?? .preferred }
    private var look: TableLook { TableLook(style: style, family: TableStyle.preferredFamily, textSize: TableStyle.preferredSize) }

    var csvDocument: CSVDocument? { document as? CSVDocument }

    private let sqlSession = SQLSession()
    private var sqlSidebar: SQLSidebar?
    /// What was typed into the sidebar, for when it is opened again.
    private var sqlDraft = ""
    /// What SQL knows of the tables, as the last question left it.
    private var sqlTables: [SQLSession.Table] = []
    private var sqlRefresh: DispatchWorkItem?

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 1000, height: 640),
            styleMask: [.titled, .closable, .miniaturizable, .resizable],
            backing: .buffered, defer: true)
        window.minSize = NSSize(width: 480, height: 240)
        window.isReleasedWhenClosed = false
        // The app starts with what is opened, not with the windows of last time.
        window.isRestorable = false
        // Further files come as tabs of the same window.
        window.tabbingMode = .preferred
        window.tabbingIdentifier = "table"
        super.init(window: window)
        // The first window comes where and as large as the last one was; further ones step aside from it.
        shouldCascadeWindows = Self.hasVisibleWindow
        if !window.setFrameUsingName(Self.frameName) { window.center() }
        for name in [NSWindow.didMoveNotification, NSWindow.didResizeNotification] {
            NotificationCenter.default.addObserver(self, selector: #selector(rememberFrame), name: name, object: window)
        }
        NotificationCenter.default.addObserver(self, selector: #selector(enteredFullScreen),
                                               name: NSWindow.didEnterFullScreenNotification, object: window)
        NotificationCenter.default.addObserver(self, selector: #selector(leftFullScreen),
                                               name: NSWindow.didExitFullScreenNotification, object: window)
        #if DEBUG
        // For the screenshots of the store: `-shotSize 1440x900` gives the window that size.
        let shot = UserDefaults.standard.string(forKey: "shotSize")?.split(separator: "x").compactMap { Double($0) } ?? []
        if shot.count == 2 { window.setFrame(NSRect(x: 40, y: 40, width: shot[0], height: shot[1]), display: false) }
        #endif
        NotificationCenter.default.addObserver(self, selector: #selector(applyStyle),
                                               name: TableStyle.preferenceDidChange, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(windowBecameKey),
                                               name: NSWindow.didBecomeKeyNotification, object: window)
        // Closing a window or quitting: keep how the file was looked at.
        NotificationCenter.default.addObserver(self, selector: #selector(remember),
                                               name: NSWindow.willCloseNotification, object: window)
        NotificationCenter.default.addObserver(self, selector: #selector(remember),
                                               name: NSApplication.willTerminateNotification, object: nil)
    }

    // MARK: Where the window was

    private static let frameName = "TableWindow"
    private static let fullScreenKey = "TableWindowFullScreen"

    private static var hasVisibleWindow: Bool {
        NSApp.windows.contains { $0.isVisible && $0.windowController is TableWindowController }
    }

    @objc private func rememberFrame() {
        // In full screen the frame is that of the display; what counts is the one from before.
        guard let window, window.isVisible, !window.styleMask.contains(.fullScreen) else { return }
        #if DEBUG
        if UserDefaults.standard.string(forKey: "shotSize") != nil { return }
        #endif
        window.saveFrame(usingName: Self.frameName)
    }

    @objc private func enteredFullScreen() { UserDefaults.standard.set(true, forKey: Self.fullScreenKey) }
    @objc private func leftFullScreen() { UserDefaults.standard.set(false, forKey: Self.fullScreenKey) }

    private func restoreFullScreen() {
        DispatchQueue.main.async { [weak self] in
            guard let window = self?.window, window.isVisible, !window.styleMask.contains(.fullScreen) else { return }
            window.toggleFullScreen(nil)
        }
    }

    @objc func remember() {
        guard let url = csvDocument?.fileURL, let sheet else { return }
        var view = sheet.fileView
        view.style = chosenStyle?.rawValue
        view.labels = chosenLabels?.rawValue
        FileMemory.remember(view, of: url)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    private func makeSheet(for document: CSVDocument) -> SheetView {
        let sheet = SheetView(document: document, style: look)
        let content = TableContentView(sheet: sheet, statusBar: statusBar)
        content.frame = NSRect(x: 0, y: 0, width: 1000, height: 640)
        let size = window?.contentLayoutRect.size ?? content.frame.size
        window?.contentView = content
        window?.setContentSize(size)
        window?.initialFirstResponder = sheet.cellsView
        sheet.selectionChanged = { [weak self, weak sheet] in
            guard let self, let sheet, let document = self.csvDocument else { return }
            self.statusBar.update(document: document, sheet: sheet)
            self.updateSearchBar()
        }
        sheet.contentChanged = { [weak self] in self?.findMatches() }
        sheet.columnTools = { [weak self] column in self?.showTools(of: column) }
        searchBar.queryChanged = { [weak self] in self?.queryChanged() }
        searchBar.replacementChanged = { [weak self] in self?.updateSearchBar() }
        searchBar.step = { [weak self] forward in self?.step(forward: forward) }
        searchBar.replace = { [weak self] all in self?.replace(all: all) }
        searchBar.close = { [weak self] in self?.closeSearch() }
        filterBar.columnTitles = { [weak self] in self?.columnTitles ?? [] }
        filterBar.suggestions = { [weak self] column, prefix in self?.values(inColumn: column, startingWith: prefix) ?? [] }
        filterBar.filterChanged = { [weak self] in
            guard let self else { return }
            self.sheet?.setFilter(self.filterBar.filter)
        }
        filterBar.heightChanged = { [weak self] in self?.content?.relayout() }
        filterBar.close = { [weak self] in self?.closeFilter() }
        sheet.columnLabels = columnLabels
        self.sheet = sheet
        return sheet
    }

    /// The „+“ of the tab bar; its being here makes the button show.
    override func newWindowForTab(_ sender: Any?) {
        NSDocumentController.shared.newDocument(sender)
    }

    /// A window coming up counts as use; now and then it carries the offer to be the default app.
    override func showWindow(_ sender: Any?) {
        let appears = window?.isVisible == false
        let restores = !Self.hasVisibleWindow && UserDefaults.standard.bool(forKey: Self.fullScreenKey)
        super.showWindow(sender)
        if restores { restoreFullScreen() }
        if appears, let window { DefaultAppOffer.offerIfDue(in: window) }
    }

    // MARK: Showing the table

    /// Builds the grid anew, after opening or reverting.
    func reload() {
        guard let document = csvDocument else { return }
        // Reverting keeps what is on screen.
        remember()
        let remembered = document.fileURL.flatMap(FileMemory.view(of:))
        chosenStyle = remembered?.style.flatMap(TableStyle.init) ?? chosenStyle
        chosenLabels = remembered?.labels.flatMap(ColumnLabels.init) ?? chosenLabels
        let sheet = sheet ?? makeSheet(for: document)
        sheet.setStyle(look)
        sheet.columnLabels = columnLabels
        sheet.reload()
        if let remembered { sheet.restore(remembered) }
        showIssues(document.issues)
        changesSummarized()
        window?.makeFirstResponder(sheet.cellsView)
    }

    func cellChanged() {
        sheet?.cellChanged()
        scheduleSQLRefresh()
    }

    // MARK: Changes against the file

    /// The line under the title says whether and how the table was edited.
    func changesSummarized() {
        window?.subtitle = csvDocument?.changeDescription ?? ""
    }

    @objc func goToNextChange(_ sender: Any?) { goToChange(forward: true) }
    @objc func goToPreviousChange(_ sender: Any?) { goToChange(forward: false) }

    private func goToChange(forward: Bool) {
        guard let document = csvDocument, let sheet, !document.summary.places.isEmpty else { return NSSound.beep() }
        sheet.commitEditing()
        let places = document.summary.places
        let here = (Int32(sheet.record(ofRow: sheet.selection.anchor.row)), Int32(sheet.selection.anchor.column))
        var index = (forward ? places.firstIndex { ($0.record, $0.column) > here } : places.lastIndex { ($0.record, $0.column) < here })
            ?? (forward ? 0 : places.count - 1)
        // A row the filter hides is passed over.
        for _ in places.indices {
            let place = places[index]
            if sheet.show(record: Int(place.record), column: Int(place.column)) { return }
            index = (index + (forward ? 1 : places.count - 1)) % places.count
        }
        NSSound.beep()
    }

    @objc func discardAllChanges(_ sender: Any?) {
        sheet?.commitEditing()
        csvDocument?.discardAllChanges()
    }

    @objc func toggleChangeMarks(_ sender: Any?) { TableStyle.highlightsChanges.toggle() }

    func structureChanged(columns: CSVDocument.IndexChange, records: CSVDocument.IndexChange, select: CSVDocument.Selection?) {
        sheet?.structureChanged(columns: columns, records: records, select: select)
        scheduleSQLRefresh()
        // The places are those of the file as read.
        if case .none = records {} else { closeIssues() }
        if filterBar.superview != nil { filterBar.columnsChanged(columns) }
    }

    func commitEditing() { sheet?.commitEditing() }

    @objc private func windowBecameKey() {
        csvDocument?.checkForOutsideChanges()
        refreshSQLEntries()
    }

    // MARK: Faults of the file

    private let issueBar = IssueBar()

    private func showIssues(_ issues: [FileIssue]) {
        guard !issues.isEmpty else { return closeIssues() }
        issueBar.set(issues)
        issueBar.show = { [weak self] record, column in
            if self?.sheet?.show(record: record, column: column) != true { NSSound.beep() }
        }
        issueBar.close = { [weak self] in self?.closeIssues() }
        content?.show(issueBar)
    }

    private func closeIssues() {
        if issueBar.superview != nil { content?.hide(issueBar) }
    }

    // MARK: Search and replace

    private var content: TableContentView? { window?.contentView as? TableContentView }
    private var isSearching: Bool { searchBar.superview != nil }

    private func showSearch(replacing: Bool) {
        guard let content else { return }
        sheet?.commitEditing()
        searchBar.showsReplace = replacing
        content.show(searchBar, atTop: true)
        queryChanged()
        window?.makeFirstResponder(searchBar.field)
    }

    private func closeSearch() {
        content?.hide(searchBar)
        sheet?.search = nil
        sheet?.searchColumns = nil
        matches = []
        window?.makeFirstResponder(sheet?.cellsView)
    }

    private func queryChanged() {
        guard let sheet else { return }
        // The columns are those selected when the box is ticked.
        if searchBar.selectionOnly.state == .on {
            if sheet.searchColumns == nil { sheet.searchColumns = sheet.selectedColumns }
        } else {
            sheet.searchColumns = nil
        }
        sheet.search = searchBar.query
        findMatches()
    }

    private func findMatches() {
        guard isSearching, let sheet else { return }
        matches = sheet.matches()
        updateSearchBar()
    }

    /// The match the selection is on.
    private var currentMatch: GridPosition? {
        guard let sheet, sheet.selection.kind == .cells else { return nil }
        // The matches are in reading order, and there may be millions of them.
        let here = sheet.selection.anchor
        var low = 0, high = matches.count
        while low < high {
            let middle = (low + high) / 2
            if (matches[middle].row, matches[middle].column) < (here.row, here.column) { low = middle + 1 } else { high = middle }
        }
        return low < matches.count && matches[low] == here ? here : nil
    }

    private func replaced(_ position: GridPosition) -> String {
        guard let sheet, let query = sheet.search else { return "" }
        return query.replacing(in: sheet.text(at: position), with: searchBar.replacementText)
    }

    private func updateSearchBar() {
        guard isSearching, let sheet else { return }
        var preview = ""
        if searchBar.showsReplace, let position = currentMatch {
            preview = String(localized: "„\(sheet.text(at: position))“ wird zu „\(replaced(position))“")
        }
        searchBar.update(matches: matches.count, preview: preview)
    }

    /// Selects the next match after the selection, or the one before it, going round at the ends.
    private func step(forward: Bool) {
        guard let sheet, !matches.isEmpty else { return NSSound.beep() }
        let here = sheet.selection.anchor
        let next = forward
            ? matches.first { ($0.row, $0.column) > (here.row, here.column) } ?? matches.first
            : matches.last { ($0.row, $0.column) < (here.row, here.column) } ?? matches.last
        if let next { sheet.select(next) }
    }

    private func replace(all: Bool) {
        guard let sheet, sheet.search != nil else { return }
        if all {
            sheet.write(matches.map { ($0, replaced($0)) }, actionName: String(localized: "Alle ersetzen"))
        } else if let position = currentMatch {
            sheet.write([(position, replaced(position))], actionName: String(localized: "Ersetzen"))
            step(forward: true)
        } else {
            step(forward: true)
        }
    }

    @objc func showFind(_ sender: Any?) { showSearch(replacing: false) }
    @objc func showReplace(_ sender: Any?) { showSearch(replacing: true) }

    @objc func findNext(_ sender: Any?) {
        searchBar.flush()
        if isSearching { step(forward: true) } else { showSearch(replacing: false) }
    }

    @objc func findPrevious(_ sender: Any?) {
        searchBar.flush()
        if isSearching { step(forward: false) } else { showSearch(replacing: false) }
    }

    // MARK: Filter

    /// The header's names, or the column titles where there is none.
    var columnTitles: [String] {
        guard let document = csvDocument else { return [] }
        return (0..<document.columnCount).map { column in
            let name = document.hasHeaderRow ? document.cell(row: 0, column: column) : ""
            return name.isEmpty ? String(localized: "Spalte \(columnLabels.title(of: column))") : name
        }
    }

    /// Up to 50 different values of a column that begin with the prefix, sorted.
    private func values(inColumn column: Int, startingWith prefix: String) -> [String] {
        guard let document = csvDocument, let sheet else { return [] }
        var found = Set<String>()
        for record in document.rows.dropFirst(sheet.headerOffset) where column < record.count && !record[column].isEmpty {
            if record[column].range(of: prefix, options: [.anchored, .caseInsensitive]) != nil {
                found.insert(record[column])
                if found.count == 50 { break }
            }
        }
        return found.sorted { $0.localizedStandardCompare($1) == .orderedAscending }
    }

    private func showFilter(column: Int?) {
        guard let content, let sheet else { return }
        sheet.commitEditing()
        content.show(filterBar)
        if filterBar.isEmpty || column != nil {
            let field = filterBar.add(column: column ?? sheet.selectedColumns.first ?? 0)
            content.relayout()
            window?.makeFirstResponder(field)
        }
    }

    private func closeFilter() {
        content?.hide(filterBar)
        filterBar.clear()
        sheet?.setFilter(nil)
        window?.makeFirstResponder(sheet?.cellsView)
    }

    /// Writes what can be seen, filtered and without the hidden columns, into a file of its own.
    @objc func exportVisible(_ sender: Any?) {
        guard let window, let sheet, let document = csvDocument else { return }
        sheet.commitEditing()
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.commaSeparatedText, .tabSeparatedText]
        let name = (document.displayName as NSString).deletingPathExtension
        panel.nameFieldStringValue = String(localized: "\(name) (Auszug)") + ".csv"
        panel.beginSheetModal(for: window) { response in
            guard response == .OK, let url = panel.url else { return }
            do {
                let tabs = UTType(filenameExtension: url.pathExtension)?.conforms(to: .tabSeparatedText) == true
                try document.data(records: sheet.visibleRecords, columns: sheet.visibleColumns, tabSeparated: tabs)
                    .write(to: url, options: .atomic)
            } catch {
                NSAlert(error: error).beginSheetModal(for: window)
            }
        }
    }

    // MARK: Splitting and appending

    @objc func appendFiles(_ sender: Any?) {
        guard let window, let document = csvDocument else { return }
        sheet?.commitEditing()
        let panel = NSOpenPanel()
        panel.allowedContentTypes = DocumentController.openableTypes
        panel.allowsMultipleSelection = true
        panel.message = document.hasHeaderRow
            ? String(localized: "Die Spalten werden nach den Kopfzeilen zugeordnet.")
            : String(localized: "Die Spalten werden nach ihrer Position zugeordnet.")
        panel.prompt = String(localized: "Anhängen")
        panel.beginSheetModal(for: window) { response in
            guard response == .OK else { return }
            do {
                let urls = panel.urls.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
                document.append(try urls.map(CSVDocument.cells(of:)))
            } catch {
                NSAlert(error: error).beginSheetModal(for: window)
            }
        }
    }

    @objc func splitFile(_ sender: Any?) {
        guard let window, let sheet, csvDocument != nil else { return }
        sheet.commitEditing()
        let options = SplitOptions(columns: columnTitles, selected: sheet.selectedColumns.first ?? 0)
        let alert = NSAlert()
        alert.messageText = String(localized: "Datei teilen")
        alert.informativeText = sheet.headerOffset > 0
            ? String(localized: "Geteilt werden die sichtbaren Zeilen und Spalten. Jede Datei bekommt die Kopfzeile.")
            : String(localized: "Geteilt werden die sichtbaren Zeilen und Spalten.")
        alert.accessoryView = options.view
        alert.addButton(withTitle: String(localized: "Ordner wählen …"))
        alert.addButton(withTitle: String(localized: "Abbrechen"))
        alert.beginSheetModal(for: window) { [weak self] response in
            guard response == .alertFirstButtonReturn else { return }
            // The panel can only open once the alert is gone.
            DispatchQueue.main.async { self?.chooseFolder(splittingBy: options.column, size: options.size) }
        }
    }

    private func chooseFolder(splittingBy column: Int?, size: Int) {
        guard let window else { return }
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = String(localized: "Hier speichern")
        panel.directoryURL = csvDocument?.fileURL?.deletingLastPathComponent()
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let folder = panel.url else { return }
            DispatchQueue.main.async { self?.split(into: folder, by: column, size: size) }
        }
    }

    private func split(into folder: URL, by column: Int?, size: Int) {
        guard let window, let sheet, let document = csvDocument else { return }
        let header = sheet.headerOffset > 0 ? [0] : []
        let records = sheet.visibleRecords.filter { $0 >= sheet.headerOffset && $0 < document.rows.count }
        let parts = column.map { column in
            SplitAndMerge.parts(of: records) { document.cell(row: $0, column: column) }
        } ?? SplitAndMerge.parts(of: records, size: size)
        let columns = sheet.visibleColumns
        let name = (document.displayName as NSString).deletingPathExtension
        let ending = document.fileURL?.pathExtension ?? ""
        let pathExtension = ending.isEmpty ? "csv" : ending
        let tabs = UTType(filenameExtension: pathExtension)?.conforms(to: .tabSeparatedText) == true
        let write = {
            do {
                var written = Set<String>()
                for part in parts {
                    let stem = name + "-" + SplitAndMerge.fileNamePart(part.suffix, empty: String(localized: "leer"))
                    // Nothing that is there gets replaced.
                    var file = stem, number = 1
                    var url = folder.appendingPathComponent(file + "." + pathExtension)
                    while written.contains(file.lowercased()) || FileManager.default.fileExists(atPath: url.path) {
                        number += 1
                        file = "\(stem) \(number)"
                        url = folder.appendingPathComponent(file + "." + pathExtension)
                    }
                    written.insert(file.lowercased())
                    try document.data(records: header + part.records, columns: columns, tabSeparated: tabs)
                        .write(to: url, options: .withoutOverwriting)
                }
                NSWorkspace.shared.open(folder)
            } catch {
                NSAlert(error: error).beginSheetModal(for: window)
            }
        }
        guard parts.count > 100 else { return write() }
        let alert = NSAlert()
        alert.messageText = String(localized: "\(parts.count) Dateien anlegen?")
        alert.addButton(withTitle: String(localized: "Anlegen"))
        alert.addButton(withTitle: String(localized: "Abbrechen"))
        alert.beginSheetModal(for: window) { if $0 == .alertFirstButtonReturn { write() } }
    }

    /// What is shown, for the printer: the visible rows and columns under the header line.
    func printView() -> PrintView? {
        guard let sheet, let document = csvDocument else { return nil }
        let records = sheet.visibleRecords.filter { $0 >= sheet.headerOffset && $0 < document.rows.count }
        let columns = sheet.visibleColumns
        let titles = columns.map { sheet.headerOffset > 0 ? document.cell(row: 0, column: $0) : columnTitles[$0] }
        return PrintView(titles: titles, widths: columns.map(sheet.width(of:)), rowCount: records.count, look: look,
                         name: document.displayName) { row, column in
            document.cell(row: records[row], column: columns[column])
        }
    }

    @objc func hideColumns(_ sender: Any?) { sheet?.hideSelectedColumns() }
    @objc func showAllColumns(_ sender: Any?) { sheet?.showAllColumns() }

    @objc func showColumnTools(_ sender: Any?) {
        guard let column = sheet?.selectedColumns.first else { return }
        showTools(of: column)
    }

    private var columnPopover: NSPopover?

    /// Figures for every column as a new table, one row for each column.
    @objc func analyzeColumns(_ sender: Any?) {
        guard let sheet, let document = csvDocument, let window else { return }
        sheet.commitEditing()
        let names = columnTitles
        let table = document.rows
        let headerRows = sheet.headerOffset
        let panel = ProgressPanel(String(localized: "Spalten werden analysiert …"))
        panel.begin(on: window)
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let rows = ColumnAnalysis.rows(names: names, table: table, skipping: headerRows) { done in
                DispatchQueue.main.async { panel.show(Double(done) / Double(max(1, names.count))) }
            }
            DispatchQueue.main.async {
                panel.close()
                guard let self, let document = self.csvDocument else { return }
                let base = (document.displayName as NSString).deletingPathExtension
                let result = CSVDocument.result(header: ColumnAnalysis.header, rows: rows,
                                                title: "\(String(localized: "Spaltenanalyse")) – \(base)", like: document)
                NSDocumentController.shared.addDocument(result)
                result.makeWindowControllers()
                result.showWindows()
                if !SQLResults.closesWithoutAsking { result.updateChangeCount(.changeDone) }
            }
        }
    }

    private func showTools(of column: Int) {
        guard let sheet, let document = csvDocument, column < document.columnCount else { return }
        sheet.commitEditing()
        columnPopover?.close()
        let cells = document.rows.dropFirst(sheet.headerOffset).map { column < $0.count ? $0[column] : "" }
        let current = filterBar.listCondition(column: column)
        let tools = ColumnToolsController(name: columnTitles[column], cells: cells,
                                          current: current.map { ($0.values, $0.comparison == .noneOf) })
        tools.sort = { [weak sheet] ascending in sheet?.sort(by: column, ascending: ascending) }
        tools.filter = { [weak self] choice in self?.pick(column: column, choice) }
        let popover = NSPopover()
        popover.contentViewController = tools
        popover.behavior = .transient
        let anchor = sheet.headerAnchor(of: column)
        popover.show(relativeTo: anchor.rect, of: anchor.view, preferredEdge: .maxY)
        columnPopover = popover
    }

    private func pick(column: Int, _ choice: (values: [String], excluded: Bool)?) {
        guard let content else { return }
        if choice != nil { content.show(filterBar) }
        filterBar.pick(column: column, choice)
        content.relayout()
    }

    @objc func freezeColumns(_ sender: Any?) {
        sheet?.freezeColumns()
    }

    @objc func freezeRows(_ sender: Any?) {
        sheet?.freezeRows()
    }

    @objc func unfreeze(_ sender: Any?) { sheet?.unfreeze() }

    @objc func showFilterBar(_ sender: Any?) { showFilter(column: nil) }
    @objc func removeFilter(_ sender: Any?) { closeFilter() }
    @objc func filterByColumn(_ sender: Any?) { showFilter(column: sheet?.selectedColumns.first) }

    // MARK: File format

    @objc func rereadWith(_ sender: NSMenuItem) {
        guard let window, let document = csvDocument, let value = sender.representedObject as? String,
              let number = UInt(value.dropFirst()) else { return }
        let read = {
            do {
                try document.reread { format in
                    if value.hasPrefix("d") { format.delimiter = UInt8(number) } else { format.encoding = number }
                }
            } catch {
                NSAlert(error: error).beginSheetModal(for: window)
            }
        }
        guard document.isDocumentEdited else { return read() }
        let alert = NSAlert()
        alert.messageText = String(localized: "Neu einlesen und Änderungen verwerfen?")
        alert.informativeText = String(localized: "Die Datei wird so gelesen, wie sie zuletzt gesichert wurde.")
        alert.addButton(withTitle: String(localized: "Neu einlesen"))
        alert.addButton(withTitle: String(localized: "Abbrechen"))
        alert.beginSheetModal(for: window) { if $0 == .alertFirstButtonReturn { read() } }
    }

    @objc func saveWith(_ sender: NSMenuItem) {
        guard let document = csvDocument, let value = sender.representedObject as? String else { return }
        sheet?.commitEditing()
        let rest = String(value.dropFirst())
        switch value.first {
        case "d": document.setSaveFormat(delimiter: UInt8(rest))
        case "e": document.setSaveFormat(encoding: UInt(rest).map(String.Encoding.init(rawValue:)), byteOrderMark: false)
        case "b": document.setSaveFormat(encoding: .utf8, byteOrderMark: true)
        default: document.setSaveFormat(lineEnding: rest)
        }
    }

    /// Ticks what the file is written with now.
    private func formatState(of item: NSMenuItem) -> Bool {
        guard let document = csvDocument, let value = item.representedObject as? String else { return false }
        let format = document.format, rest = String(value.dropFirst())
        switch value.first {
        case "d": return UInt8(rest) == format.delimiter
        case "e": return UInt(rest) == format.encoding.rawValue && !format.byteOrderMark
        case "b": return format.byteOrderMark
        default: return rest == format.lineEnding
        }
    }

    // MARK: Style

    @objc private func applyStyle() {
        sheet?.setStyle(look)
        sheet?.columnLabels = columnLabels
    }

    @objc func useColumnNumbers(_ sender: Any?) {
        chosenLabels = .numbers
        applyStyle()
    }

    @objc func useColumnLetters(_ sender: Any?) {
        chosenLabels = .letters
        applyStyle()
    }

    @objc func useStandardStyle(_ sender: Any?) {
        chosenStyle = .standard
        applyStyle()
    }

    @objc func useCompactStyle(_ sender: Any?) {
        chosenStyle = .compact
        applyStyle()
    }

    /// The text size is a preference, the same in all windows.
    @objc func makeTextBigger(_ sender: Any?) { TableStyle.preferredSize = look.textSize + 1 }

    @objc func makeTextSmaller(_ sender: Any?) { TableStyle.preferredSize = look.textSize - 1 }

    @objc func useStandardTextSize(_ sender: Any?) { TableStyle.preferredSize = nil }

    // MARK: Text editor

    /// Shows the file as it is, in the app that opens plain text.
    @objc func openInTextEditor(_ sender: Any?) {
        guard let document = csvDocument, let url = document.fileURL, let type = document.fileType, let window else { return }
        sheet?.commitEditing()
        let open = {
            var editor = NSWorkspace.shared.urlForApplication(toOpen: UTType.plainText)
            if editor.map(DefaultAppOffer.isSemikolon) ?? true {
                editor = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.apple.TextEdit")
            }
            guard let editor else { return }
            NSWorkspace.shared.open([url], withApplicationAt: editor, configuration: NSWorkspace.OpenConfiguration()) { _, error in
                if let error { DispatchQueue.main.async { NSAlert(error: error).runModal() } }
            }
        }
        guard document.isDocumentEdited else { return open() }
        let alert = NSAlert()
        alert.messageText = String(localized: "Die Änderungen sind noch nicht gesichert.")
        alert.informativeText = String(localized: "Der Texteditor zeigt, was in der Datei steht.")
        alert.addButton(withTitle: String(localized: "Sichern und öffnen"))
        alert.addButton(withTitle: String(localized: "Ohne Sichern öffnen"))
        alert.addButton(withTitle: String(localized: "Abbrechen"))
        alert.beginSheetModal(for: window) { response in
            switch response {
            case .alertFirstButtonReturn:
                document.save(to: url, ofType: type, for: .saveOperation) { error in
                    if let error { document.presentError(error) } else { open() }
                }
            case .alertSecondButtonReturn:
                open()
            default:
                break
            }
        }
    }

    // MARK: Rows and columns

    /// New rows and columns go next to the selection, as many as are selected.
    @objc func insertRowAbove(_ sender: Any?) {
        guard let document = csvDocument, let sheet else { return }
        sheet.commitEditing()
        let records = sheet.selectedRecords
        document.insertRows(at: records.first ?? sheet.headerOffset, count: max(records.count, 1))
    }

    @objc func insertRowBelow(_ sender: Any?) {
        guard let document = csvDocument, let sheet else { return }
        sheet.commitEditing()
        let records = sheet.selectedRecords
        let fallback = sheet.selectedRowRange.lowerBound < 0 ? sheet.headerOffset : document.rows.count
        document.insertRows(at: records.last.map { $0 + 1 } ?? fallback, count: max(records.count, 1))
    }

    @objc func insertColumnLeft(_ sender: Any?) {
        guard let document = csvDocument, let sheet else { return }
        sheet.commitEditing()
        let columns = sheet.selectedColumns
        document.insertColumns(at: columns.first ?? 0, count: max(columns.count, 1))
    }

    @objc func insertColumnRight(_ sender: Any?) {
        guard let document = csvDocument, let sheet else { return }
        sheet.commitEditing()
        let columns = sheet.selectedColumns
        document.insertColumns(at: columns.last.map { $0 + 1 } ?? document.columnCount, count: max(columns.count, 1))
    }

    @objc func deleteSelectedRows(_ sender: Any?) {
        guard let sheet else { return }
        csvDocument?.deleteRows(sheet.selectedRecords)
    }

    @objc func deleteSelectedColumns(_ sender: Any?) {
        guard let sheet else { return }
        csvDocument?.deleteColumns(sheet.selectedColumns)
    }

    @objc func moveRowsUp(_ sender: Any?) {
        guard let sheet, let first = sheet.selectedRecords.first else { return }
        csvDocument?.moveRows(sheet.selectedRecords, to: max(first - 1, sheet.headerOffset))
    }

    @objc func moveRowsDown(_ sender: Any?) {
        guard let document = csvDocument, let sheet, let last = sheet.selectedRecords.last else { return }
        document.moveRows(sheet.selectedRecords, to: min(last + 2, document.rows.count))
    }

    @objc func moveColumnsLeft(_ sender: Any?) {
        guard let sheet, let first = sheet.selectedColumns.first else { return }
        csvDocument?.moveColumns(sheet.selectedColumns, to: max(first - 1, 0))
    }

    @objc func moveColumnsRight(_ sender: Any?) {
        guard let document = csvDocument, let sheet, let last = sheet.selectedColumns.last else { return }
        document.moveColumns(sheet.selectedColumns, to: min(last + 2, document.columnCount))
    }

    /// Whole columns if columns are selected, else the rows of the selection.
    @objc func duplicateSelection(_ sender: Any?) {
        guard let sheet else { return }
        if sheet.selection.kind == .columns {
            csvDocument?.duplicateColumns(sheet.selectedColumns)
        } else {
            csvDocument?.duplicateRows(sheet.selectedRecords)
        }
    }

    /// The data records the dialogs show as examples.
    private var exampleRecords: [[String]] {
        guard let document = csvDocument, let sheet else { return [] }
        return Array(document.rows.dropFirst(sheet.headerOffset).prefix(50))
    }

    @objc func sortAscending(_ sender: Any?) {
        guard let column = sheet?.selectedColumns.first else { return }
        sheet?.sort(by: column, ascending: true)
    }

    @objc func sortDescending(_ sender: Any?) {
        guard let column = sheet?.selectedColumns.first else { return }
        sheet?.sort(by: column, ascending: false)
    }

    @objc func splitSelectedColumn(_ sender: Any?) {
        sheet?.commitEditing()
        guard let window, let column = sheet?.selectedColumns.first else { return }
        let values = exampleRecords.compactMap { column < $0.count && !$0[column].isEmpty ? $0[column] : nil }
        ColumnDialog.split(column: values, in: window) { [weak self] separator in
            self?.csvDocument?.splitColumn(column, by: separator)
        }
    }

    @objc func joinSelectedColumns(_ sender: Any?) {
        sheet?.commitEditing()
        guard let window, let columns = sheet?.selectedColumns, columns.count > 1 else { return }
        let rows = exampleRecords.map { record in columns.compactMap { $0 < record.count ? record[$0] : nil } }
        ColumnDialog.join(rows: rows, in: window) { [weak self] separator in
            self?.csvDocument?.joinColumns(columns, with: separator)
        }
    }

    @objc func toggleHeaderRow(_ sender: Any?) {
        guard let document = csvDocument else { return }
        sheet?.commitEditing()
        document.setHeaderRow(!document.hasHeaderRow)
        reload()
    }

    @objc func toggleReadOnly(_ sender: Any?) {
        guard let document = csvDocument else { return }
        sheet?.commitEditing()
        document.setReadOnly(!document.isReadOnly)
        synchronizeWindowTitleWithDocumentName()
        statusBar.readOnly = document.isReadOnly
    }

    override func windowTitle(forDocumentDisplayName displayName: String) -> String {
        csvDocument?.isReadOnly == true ? String(localized: "\(displayName) – Nur lesen") : displayName
    }

    /// Commands that change the table; they are off while it is locked.
    private static let changingActions: [Selector] = [
        #selector(insertRowAbove(_:)), #selector(insertRowBelow(_:)), #selector(moveRowsUp(_:)), #selector(moveRowsDown(_:)),
        #selector(deleteSelectedRows(_:)), #selector(insertColumnLeft(_:)), #selector(insertColumnRight(_:)),
        #selector(moveColumnsLeft(_:)), #selector(moveColumnsRight(_:)), #selector(deleteSelectedColumns(_:)),
        #selector(duplicateSelection(_:)), #selector(sortAscending(_:)), #selector(sortDescending(_:)),
        #selector(splitSelectedColumn(_:)), #selector(joinSelectedColumns(_:)), #selector(convertDates(_:)),
        #selector(appendFiles(_:)), #selector(discardAllChanges(_:)),
    ]

    func validateMenuItem(_ item: NSMenuItem) -> Bool {
        if csvDocument?.isReadOnly == true, let action = item.action, Self.changingActions.contains(action) { return false }
        switch item.action {
        case #selector(toggleReadOnly(_:)):
            item.state = csvDocument?.isReadOnly == true ? .on : .off
            return true
        case #selector(saveWith(_:)):
            item.state = formatState(of: item) ? .on : .off
            return true
        case #selector(rereadWith(_:)):
            item.state = formatState(of: item) ? .on : .off
            return csvDocument?.fileURL != nil
        case #selector(useColumnNumbers(_:)):
            item.state = columnLabels == .numbers ? .on : .off
            return true
        case #selector(useColumnLetters(_:)):
            item.state = columnLabels == .letters ? .on : .off
            return true
        case #selector(useStandardStyle(_:)):
            item.state = style == .standard ? .on : .off
            return true
        case #selector(useCompactStyle(_:)):
            item.state = style == .compact ? .on : .off
            return true
        case #selector(makeTextBigger(_:)):
            return look.textSize < TableStyle.sizes.upperBound
        case #selector(makeTextSmaller(_:)):
            return look.textSize > TableStyle.sizes.lowerBound
        case #selector(useStandardTextSize(_:)):
            return TableStyle.preferredSize != nil
        case #selector(openInTextEditor(_:)):
            return csvDocument?.fileURL != nil
        case #selector(toggleSQLSidebar(_:)):
            item.title = sqlSidebar == nil ? String(localized: "SQL-Seitenleiste einblenden") : String(localized: "SQL-Seitenleiste ausblenden")
            return true
        case #selector(goToNextChange(_:)), #selector(goToPreviousChange(_:)):
            return csvDocument?.summary.places.isEmpty == false
        case #selector(discardAllChanges(_:)):
            return csvDocument?.summary.isEmpty == false
        case #selector(toggleChangeMarks(_:)):
            item.state = TableStyle.highlightsChanges ? .on : .off
            return true
        case #selector(toggleHeaderRow(_:)):
            item.state = csvDocument?.hasHeaderRow == true ? .on : .off
            return true
        // While a cell is edited, ⌘⌫ belongs to the text.
        case #selector(deleteSelectedRows(_:)):
            return sheet.map { !$0.isEditing && !$0.selectedRecords.isEmpty } ?? false
        case #selector(deleteSelectedColumns(_:)):
            return sheet.map { !$0.isEditing && !$0.selectedColumns.isEmpty } ?? false
        case #selector(hideColumns(_:)):
            return sheet.map { !$0.isEditing && !$0.selectedColumns.isEmpty } ?? false
        case #selector(showColumnTools(_:)):
            return sheet.map { !$0.isEditing && $0.selectedColumns.count == 1 } ?? false
        case #selector(freezeColumns(_:)):
            return sheet.map { !$0.selectedColumns.isEmpty } ?? false
        case #selector(freezeRows(_:)):
            return sheet.map { !$0.selectedRecords.isEmpty } ?? false
        case #selector(unfreeze(_:)):
            return sheet.map { $0.frozenColumns > 0 || $0.frozenRows > 0 } ?? false
        case #selector(showAllColumns(_:)):
            return sheet?.hiddenColumns.isEmpty == false
        case #selector(removeFilter(_:)):
            return filterBar.superview != nil
        case #selector(moveRowsUp(_:)):
            return sheet.map { !$0.isEditing && !$0.isFiltered && ($0.selectedRecords.first ?? 0) > $0.headerOffset } ?? false
        case #selector(moveRowsDown(_:)):
            return sheet.map { !$0.isEditing && !$0.isFiltered && $0.selectedRecords.last.map { $0 + 1 } ?? Int.max < (csvDocument?.rows.count ?? 0) } ?? false
        case #selector(moveColumnsLeft(_:)):
            return sheet.map { !$0.isEditing && ($0.selectedColumns.first ?? 0) > 0 } ?? false
        case #selector(moveColumnsRight(_:)):
            return sheet.map { !$0.isEditing && $0.selectedColumns.last.map { $0 + 1 } ?? Int.max < $0.dataColumns } ?? false
        case #selector(duplicateSelection(_:)):
            let columns = sheet?.selection.kind == .columns
            item.title = columns ? String(localized: "Spalten duplizieren") : String(localized: "Zeilen duplizieren")
            return sheet.map { !$0.isEditing && !(columns ? $0.selectedColumns : $0.selectedRecords).isEmpty } ?? false
        case #selector(sortAscending(_:)), #selector(sortDescending(_:)):
            return sheet.map { !$0.isEditing && $0.selectedColumns.count == 1 } ?? false
        case #selector(splitSelectedColumn(_:)):
            return sheet.map { !$0.isEditing && $0.selectedColumns.count == 1 } ?? false
        case #selector(joinSelectedColumns(_:)):
            return sheet.map { !$0.isEditing && $0.selectedColumns.count > 1 } ?? false
        default:
            return true
        }
    }
}

// MARK: SQL

extension TableWindowController {
    @objc func toggleSQLSidebar(_ sender: Any?) {
        sqlSidebar == nil ? showSQLSidebar() : hideSQLSidebar()
    }

    private func showSQLSidebar() {
        guard let content, let document = csvDocument else { return }
        sheet?.commitEditing()
        let sidebar = SQLSidebar()
        sidebar.query = sqlDraft
        sidebar.run = { [weak self] in self?.runSQL($0) }
        sidebar.stop = { [weak self] in self?.sqlSession.interrupt() }
        sidebar.close = { [weak self] in self?.hideSQLSidebar() }
        sidebar.resize = { [weak content] width in content?.sidebarWidth = width }
        sidebar.aliasRequested = { [weak self] id in self?.askForAlias(of: id) }
        sqlSidebar = sidebar
        statusBar.sqlShown = true
        content.setSidebar(sidebar)
        refreshSQLEntries()
        // What the columns hold is found out in the background.
        sqlSession.load(Array(sqlSources().prefix(1))) { [weak self] tables in
            self?.sqlTables = tables
            self?.refreshSQLEntries()
        }
        sidebar.focusEditor()
    }

    private func hideSQLSidebar() {
        sqlDraft = sqlSidebar?.query ?? sqlDraft
        content?.setSidebar(nil)
        sqlSidebar = nil
        statusBar.sqlShown = false
        window?.makeFirstResponder(sheet?.cellsView)
    }

    /// Every open table: this one as `data`, the others by their alias or the name of their file.
    private func sqlSources() -> [SQLSession.Source] {
        guard let current = csvDocument else { return [] }
        let others = NSDocumentController.shared.documents.compactMap { $0 as? CSVDocument }.filter { $0 !== current }
        // This table by its own name and as `data`; the others take what is left, with a number if need be.
        let own = current.sqlName
        let ownIsData = SQLNames.fold(own) == "data"
        let reserved = ownIsData ? [own] : [own, "data"]
        let names = SQLNames.unique(reserved + others.map(\.sqlName)).dropFirst(reserved.count)
        return [current.sqlSource(named: own, alsoCalled: ownIsData ? nil : "data", isWritable: true)] + zip(others, names).map { $0.sqlSource(named: $1) }
    }

    func scheduleSQLRefresh() {
        guard sqlSidebar != nil else { return }
        sqlRefresh?.cancel()
        let work = DispatchWorkItem { [weak self] in self?.refreshSQLEntries() }
        sqlRefresh = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5, execute: work)
    }

    /// The list in the sidebar: the tables and their columns.
    func refreshSQLEntries() {
        guard let sidebar = sqlSidebar else { return }
        let entries = sqlSources().map { source -> SQLEntry in
            let names = SQLNames.columns(header: source.hasHeader ? source.rows.first ?? [] : [], count: source.columnCount)
            let known = sqlTables.first { SQLNames.fold($0.name) == SQLNames.fold(source.name) }
            let kinds = known?.columns.count == names.count ? known?.columns.map(\.kind) : nil
            let entry = SQLEntry(title: source.name, detail: source.alsoCalled ?? source.file, insert: source.name,
                                 tooltip: source.alsoCalled.map { String(localized: "\(source.file) – heißt in SQL auch „\($0)“") } ?? source.file,
                                 documentID: source.id)
            entry.alternative = source.alsoCalled
            entry.children = names.enumerated().map { index, column in
                let label = kinds.map { kind -> String in
                    switch kind[index] {
                    case .integer: return String(localized: "Ganzzahl")
                    case .real: return String(localized: "Dezimalzahl")
                    case .text: return String(localized: "Text")
                    }
                } ?? ""
                let original = column.original.isEmpty || column.original == column.name ? nil : column.original
                let child = SQLEntry(title: column.name, detail: label, insert: column.name, tooltip: original)
                child.isColumn = true
                return child
            }
            return entry
        }
        sidebar.setEntries(entries)
    }

    private func runSQL(_ sql: String) {
        guard let document = csvDocument else { return }
        sheet?.commitEditing()
        sqlDraft = sql
        sqlSidebar?.setRunning(true)
        sqlSession.run(sql, sources: sqlSources()) { [weak self] outcome, tables, original in
            guard let self else { return }
            self.sqlTables = tables
            self.sqlSidebar?.setRunning(false)
            self.refreshSQLEntries()
            switch outcome {
            case .failure(let text):
                self.sqlSidebar?.show(text, isError: true, detail: original)
            case .edit(let edit):
                self.apply(edit, to: document)
            case .table(let header, let rows, let seconds):
                let name = (document.displayName as NSString).deletingPathExtension
                let result = CSVDocument.result(header: header, rows: rows, title: String(localized: "Abfrage – \(name)"), like: document)
                NSDocumentController.shared.addDocument(result)
                result.makeWindowControllers()
                result.showWindows()
                // Unless the setting says otherwise, a result counts as unsaved, so that closing it asks first.
                if !SQLResults.closesWithoutAsking { result.updateChangeCount(.changeDone) }
                let time = seconds.formatted(.number.precision(.fractionLength(2)))
                self.sqlSidebar?.show(rows.count == 1 ? String(localized: "1 Zeile · \(time) s") : String(localized: "\(rows.count) Zeilen · \(time) s"),
                                      isError: false)
            }
        }
    }

    /// UPDATE or DELETE found what to do; the document does it, as one step that can be undone. Many rows ask first.
    private func apply(_ edit: SQLSession.Edit, to document: CSVDocument) {
        guard !document.isReadOnly else {
            sqlSidebar?.show(String(localized: "Die Tabelle ist auf „Nur lesen“ gestellt. Schalte das im Menü Ablage aus, um sie zu ändern."), isError: true)
            return
        }
        guard edit.revision == document.revision else {
            sqlSidebar?.show(String(localized: "Die Tabelle hat sich währenddessen geändert. Führe die Anweisung noch einmal aus."), isError: true)
            return
        }
        let time = edit.seconds.formatted(.number.precision(.fractionLength(2)))
        let changed: Int
        switch edit.kind {
        case .delete: changed = edit.deleted.count
        case .insert: changed = edit.inserted.count
        case .update: changed = Set(edit.cells.map(\.record)).count
        }
        guard changed > 0 else {
            sqlSidebar?.show(edit.matched == 0 ? String(localized: "Keine Zeile betroffen.")
                             : String(localized: "Keine Änderung: Die Werte waren schon so."), isError: false)
            return
        }
        let perform = { [weak self, weak document] in
            guard let self, let document, edit.revision == document.revision else { return }
            document.undoManager?.beginUndoGrouping()
            if edit.kind == .delete {
                document.deleteRows(IndexSet(edit.deleted), actionName: String(localized: "SQL: DELETE"))
            } else if edit.kind == .insert {
                document.appendRows(edit.inserted, actionName: String(localized: "SQL: INSERT"))
            } else {
                document.write(edit.cells, actionName: String(localized: "SQL: UPDATE"))
            }
            document.undoManager?.endUndoGrouping()
            let text = edit.kind == .insert
                ? (changed == 1 ? String(localized: "1 Zeile eingefügt · \(time) s") : String(localized: "\(changed) Zeilen eingefügt · \(time) s"))
                : edit.kind == .delete
                ? (changed == 1 ? String(localized: "1 Zeile gelöscht · \(time) s") : String(localized: "\(changed) Zeilen gelöscht · \(time) s"))
                : (changed == 1 ? String(localized: "1 Zeile geändert · \(time) s") : String(localized: "\(changed) Zeilen geändert · \(time) s"))
            self.sqlSidebar?.show(text, isError: false)
            self.scheduleSQLRefresh()
            // The table has the focus, so that ⌘Z undoes this and not what was typed in the query.
            self.window?.makeFirstResponder(self.sheet?.cellsView)
        }
        guard changed > Self.rowsWithoutAsking, let window else { return perform() }
        let alert = NSAlert()
        alert.messageText = edit.kind == .insert ? String(localized: "\(changed) Zeilen einfügen?")
            : edit.kind == .delete ? String(localized: "\(changed) Zeilen löschen?") : String(localized: "\(changed) Zeilen ändern?")
        alert.informativeText = String(localized: "Du kannst das mit ⌘Z rückgängig machen.")
        alert.addButton(withTitle: edit.kind == .insert ? String(localized: "Einfügen")
                        : edit.kind == .delete ? String(localized: "Löschen") : String(localized: "Ändern"))
        alert.addButton(withTitle: String(localized: "Abbrechen"))
        alert.beginSheetModal(for: window) { response in
            if response == .alertFirstButtonReturn { perform() }
        }
    }

    private static let rowsWithoutAsking = 1000

    // MARK: Aliases

    /// A short name for a table, kept for its file.
    fileprivate func askForAlias(of id: ObjectIdentifier, problem: String? = nil) {
        let documents = NSDocumentController.shared.documents.compactMap { $0 as? CSVDocument }
        guard let target = documents.first(where: { ObjectIdentifier($0) == id }), let window else { return }
        guard let url = target.fileURL else {
            sqlSidebar?.show(String(localized: "Einen Alias können nur Tabellen bekommen, die als Datei gesichert sind."), isError: true)
            return
        }
        let alert = NSAlert()
        alert.messageText = String(localized: "Alias für „\(target.displayName)“")
        alert.informativeText = problem ?? String(localized: "Unter diesem kurzen Namen sprechen andere Tabellen diese Tabelle in SQL an. Leer lassen, um den Alias zu entfernen.")
        let field = NSTextField(frame: NSRect(x: 0, y: 0, width: 260, height: 24))
        field.stringValue = FileMemory.alias(of: url) ?? ""
        alert.accessoryView = field
        alert.addButton(withTitle: String(localized: "Sichern"))
        alert.addButton(withTitle: String(localized: "Abbrechen"))
        alert.window.initialFirstResponder = field
        alert.beginSheetModal(for: window) { [weak self] response in
            guard response == .alertFirstButtonReturn, let self else { return }
            let text = field.stringValue.trimmingCharacters(in: .whitespacesAndNewlines)
            if !text.isEmpty {
                let taken = documents.filter { $0 !== target }.map(\.sqlName) + ["data"]
                if SQLNames.identifier(text) != text {
                    return self.askForAlias(of: id, problem: String(localized: "Nur Buchstaben, Ziffern und _ sind erlaubt. Der Name darf nicht mit einer Ziffer beginnen und kein SQL-Wort sein."))
                }
                if taken.contains(where: { SQLNames.fold($0) == SQLNames.fold(text) }) {
                    return self.askForAlias(of: id, problem: String(localized: "Diesen Namen hat schon eine andere Tabelle."))
                }
            }
            FileMemory.setAlias(text, of: url)
            for case let controller as TableWindowController in documents.flatMap(\.windowControllers) { controller.refreshSQLEntries() }
        }
    }
}
