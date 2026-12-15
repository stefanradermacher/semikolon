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

/// A table or a column in the list of the sidebar.
final class SQLEntry {
    let title: String
    let detail: String
    /// What a double-click puts into the question.
    let insert: String
    let tooltip: String?
    /// For tables: the document it is, so that a short name can be given to it.
    let documentID: ObjectIdentifier?
    var children: [SQLEntry] = []
    /// A second name of a table (`data`).
    var alternative: String?
    var isColumn = false

    init(title: String, detail: String, insert: String, tooltip: String? = nil, documentID: ObjectIdentifier? = nil) {
        self.title = title
        self.detail = detail
        self.insert = insert
        self.tooltip = tooltip
        self.documentID = documentID
    }
}

/// The right side of a window: the tables and their columns as SQL knows them, and a field to ask a question.
final class SQLSidebar: NSView, NSOutlineViewDataSource, NSOutlineViewDelegate, NSMenuDelegate, NSTextViewDelegate, NSSplitViewDelegate {
    static let minimumWidth: CGFloat = 260

    var run: ((String) -> Void)?
    var stop: (() -> Void)?
    var close: (() -> Void)?
    var resize: ((CGFloat) -> Void)?
    var aliasRequested: ((ObjectIdentifier) -> Void)?

    private var entries: [SQLEntry] = []
    private let outline = NSOutlineView()
    private let editor = QueryTextView()
    private let runButton = NSButton(title: "", target: nil, action: nil)
    private let message = NSTextField(wrappingLabelWithString: "")
    private let spinner = NSProgressIndicator()
    private var isRunning = false
    private var expanded = Set<String>()
    private var isFirstList = true
    private var scrollViews: [NSScrollView] = []
    private var split: NSSplitView?
    private let queryUndo = UndoManager()
    private let clearButton = NSButton()
    private let pasteButton = NSButton()
    private let historyButton = NSButton()
    /// Columns by table name, for completion.
    private var columnsOf: [String: [String]] = [:]
    private var needsInitialSplit = false
    /// The names of the tables and columns, for coloring.
    private var knownNames = Set<String>()

    override init(frame: NSRect) {
        super.init(frame: frame)
        build()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    var query: String {
        get { editor.string }
        set {
            editor.string = newValue
            colorQuery()
        }
    }

    /// The scroll bars follow the preference of the table.
    @objc private func applyScrollBars() {
        let style = ScrollBars.preferred.scrollerStyle
        for view in scrollViews where view.scrollerStyle != style { view.scrollerStyle = style }
    }

    @objc private func systemScrollersChanged() {
        DispatchQueue.main.async { [weak self] in self?.applyScrollBars() }
    }

    // MARK: Colors

    func textDidChange(_ notification: Notification) {
        colorQuery()
        offerCompletion()
    }

    // MARK: Completion

    /// While typing a word of two letters or more, the names that fit are offered.
    private func offerCompletion() {
        guard NSApp.currentEvent?.type == .keyDown, !editor.hasMarkedText() else { return }
        let range = editor.rangeForUserCompletion
        guard range.location != NSNotFound, range.length >= 2 else { return }
        DispatchQueue.main.async { [weak editor] in editor?.complete(nil) }
    }

    func textView(_ textView: NSTextView, completions words: [String], forPartialWordRange charRange: NSRange,
                  indexOfSelectedItem index: UnsafeMutablePointer<Int>?) -> [String] {
        let text = textView.string as NSString
        var table: String?
        if charRange.location > 0, text.character(at: charRange.location - 1) == 46 {
            var start = charRange.location - 1
            while start > 0, SQLQueryText.isWordPart(text.character(at: start - 1)) { start -= 1 }
            table = text.substring(with: NSRange(location: start, length: charRange.location - 1 - start))
        }
        index?.pointee = -1
        return SQLCompletion.candidates(partial: text.substring(with: charRange), afterTable: table,
                                        tables: entries.flatMap { [$0.title] + [$0.alternative].compactMap { $0 } }, columnsOf: columnsOf)
    }

    /// The query has its own undo, so that typing in it does not make the document "edited".
    func undoManager(for view: NSTextView) -> UndoManager? { queryUndo }

    private func colorQuery() {
        clearButton.isEnabled = !editor.string.isEmpty
        guard !editor.hasMarkedText(), let storage = editor.textStorage else { return }
        let whole = NSRange(location: 0, length: storage.length)
        let font = NSFont.monospacedSystemFont(ofSize: 12, weight: .regular)
        storage.beginEditing()
        storage.setAttributes([.font: font, .foregroundColor: NSColor.labelColor], range: whole)
        for span in SQLHighlighter.spans(in: storage.string, known: knownNames) {
            switch span.kind {
            case .keyword:
                storage.addAttributes([.foregroundColor: NSColor.systemPink, .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .semibold)], range: span.range)
            case .function: storage.addAttribute(.foregroundColor, value: NSColor.systemPurple, range: span.range)
            case .name: storage.addAttribute(.foregroundColor, value: NSColor.systemTeal, range: span.range)
            case .string: storage.addAttribute(.foregroundColor, value: NSColor.systemRed, range: span.range)
            case .number: storage.addAttribute(.foregroundColor, value: NSColor.systemBlue, range: span.range)
            case .comment: storage.addAttribute(.foregroundColor, value: NSColor.systemGray, range: span.range)
            }
        }
        storage.endEditing()
        editor.typingAttributes = [.font: font, .foregroundColor: NSColor.labelColor]
    }

    func focusEditor() { window?.makeFirstResponder(editor) }

    // MARK: Building

    private func build() {
        let title = NSTextField(labelWithString: "SQL")
        title.font = .systemFont(ofSize: 13, weight: .semibold)
        let closeButton = NSButton(image: NSImage(systemSymbolName: "xmark", accessibilityDescription: String(localized: "SQL-Seitenleiste ausblenden"))!,
                                   target: self, action: #selector(closePressed))
        closeButton.isBordered = false
        closeButton.toolTip = String(localized: "SQL-Seitenleiste ausblenden")
        closeButton.contentTintColor = .secondaryLabelColor

        outline.headerView = nil
        outline.addTableColumn(NSTableColumn(identifier: NSUserInterfaceItemIdentifier("entry")))
        outline.outlineTableColumn = outline.tableColumns[0]
        outline.dataSource = self
        outline.delegate = self
        outline.rowSizeStyle = .small
        outline.style = .inset
        outline.indentationPerLevel = 12
        outline.target = self
        outline.doubleAction = #selector(insertEntry)
        let menu = NSMenu()
        menu.delegate = self
        outline.menu = menu
        let list = NSScrollView()
        list.documentView = outline
        list.hasVerticalScroller = true
        list.drawsBackground = false
        list.autohidesScrollers = false
        list.heightAnchor.constraint(greaterThanOrEqualToConstant: 70).isActive = true
        scrollViews = [list]

        editor.font = .monospacedSystemFont(ofSize: 12, weight: .regular)
        editor.isRichText = false
        editor.allowsUndo = true
        editor.isAutomaticQuoteSubstitutionEnabled = false
        editor.isAutomaticDashSubstitutionEnabled = false
        editor.isAutomaticTextReplacementEnabled = false
        editor.isAutomaticSpellingCorrectionEnabled = false
        editor.isContinuousSpellCheckingEnabled = false
        editor.isAutomaticLinkDetectionEnabled = false
        editor.textContainerInset = NSSize(width: 4, height: 6)
        editor.isVerticallyResizable = true
        editor.isHorizontallyResizable = false
        editor.autoresizingMask = [.width]
        editor.textContainer?.widthTracksTextView = true
        editor.delegate = self
        let editorScroll = NSScrollView()
        editorScroll.documentView = editor
        editorScroll.hasVerticalScroller = true
        editorScroll.autohidesScrollers = true
        editorScroll.borderType = .bezelBorder
        scrollViews.append(editorScroll)
        applyScrollBars()
        NotificationCenter.default.addObserver(self, selector: #selector(applyScrollBars), name: TableStyle.preferenceDidChange, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(systemScrollersChanged),
                                               name: NSScroller.preferredScrollerStyleDidChangeNotification, object: nil)

        runButton.target = self
        runButton.action = #selector(runPressed)
        runButton.bezelStyle = .rounded
        runButton.keyEquivalent = "\r"
        runButton.keyEquivalentModifierMask = .command
        showRunButton()
        spinner.style = .spinning
        spinner.controlSize = .small
        spinner.isDisplayedWhenStopped = false
        message.font = .systemFont(ofSize: 11)
        message.textColor = .secondaryLabelColor
        message.maximumNumberOfLines = 2
        message.isSelectable = true

        let lower = NSView()
        let hint = NSTextField(labelWithString: "⌘↩")
        hint.font = .systemFont(ofSize: 11)
        hint.textColor = .tertiaryLabelColor
        for (button, symbol, tip, action) in [
            (clearButton, "xmark.circle", String(localized: "Eingabefeld leeren"), #selector(clearPressed)),
            (pasteButton, "doc.on.clipboard", String(localized: "Aus der Zwischenablage einfügen"), #selector(pastePressed)),
            (historyButton, "clock.arrow.circlepath", String(localized: "Frühere Abfragen"), #selector(historyPressed)),
        ] {
            button.image = NSImage(systemSymbolName: symbol, accessibilityDescription: tip)
            button.imageScaling = .scaleProportionallyDown
            button.isBordered = false
            button.contentTintColor = .secondaryLabelColor
            button.toolTip = tip
            button.target = self
            button.action = action
        }
        clearButton.isEnabled = false
        message.lineBreakMode = .byTruncatingTail
        for view in [editorScroll, runButton, spinner, hint, message, clearButton, pasteButton, historyButton] {
            view.translatesAutoresizingMaskIntoConstraints = false
            lower.addSubview(view)
        }
        NSLayoutConstraint.activate([
            editorScroll.topAnchor.constraint(equalTo: lower.topAnchor, constant: 6),
            editorScroll.leadingAnchor.constraint(equalTo: lower.leadingAnchor, constant: 6),
            editorScroll.trailingAnchor.constraint(equalTo: lower.trailingAnchor, constant: -6),
            editorScroll.heightAnchor.constraint(greaterThanOrEqualToConstant: 60),
            runButton.topAnchor.constraint(equalTo: editorScroll.bottomAnchor, constant: 8),
            runButton.trailingAnchor.constraint(equalTo: editorScroll.trailingAnchor),
            hint.centerYAnchor.constraint(equalTo: runButton.centerYAnchor),
            hint.trailingAnchor.constraint(equalTo: runButton.leadingAnchor, constant: -8),
            clearButton.centerYAnchor.constraint(equalTo: runButton.centerYAnchor),
            clearButton.leadingAnchor.constraint(equalTo: editorScroll.leadingAnchor),
            clearButton.widthAnchor.constraint(equalToConstant: 20),
            clearButton.heightAnchor.constraint(equalToConstant: 20),
            pasteButton.centerYAnchor.constraint(equalTo: runButton.centerYAnchor),
            pasteButton.leadingAnchor.constraint(equalTo: clearButton.trailingAnchor, constant: 4),
            pasteButton.widthAnchor.constraint(equalToConstant: 20),
            pasteButton.heightAnchor.constraint(equalToConstant: 20),
            spinner.centerYAnchor.constraint(equalTo: runButton.centerYAnchor),
            historyButton.centerYAnchor.constraint(equalTo: runButton.centerYAnchor),
            historyButton.leadingAnchor.constraint(equalTo: pasteButton.trailingAnchor, constant: 4),
            historyButton.widthAnchor.constraint(equalToConstant: 20),
            historyButton.heightAnchor.constraint(equalToConstant: 20),
            spinner.leadingAnchor.constraint(equalTo: historyButton.trailingAnchor, constant: 8),
            message.topAnchor.constraint(equalTo: runButton.bottomAnchor, constant: 8),
            message.heightAnchor.constraint(equalToConstant: 28),
            message.leadingAnchor.constraint(equalTo: editorScroll.leadingAnchor),
            message.trailingAnchor.constraint(equalTo: editorScroll.trailingAnchor),
            message.bottomAnchor.constraint(equalTo: lower.bottomAnchor, constant: -6),
        ])

        let split = NSSplitView()
        split.isVertical = false
        split.dividerStyle = .thin
        list.translatesAutoresizingMaskIntoConstraints = false
        lower.translatesAutoresizingMaskIntoConstraints = false
        split.addArrangedSubview(list)
        split.addArrangedSubview(lower)
        split.setHoldingPriority(NSLayoutConstraint.Priority(250), forSubviewAt: 0)
        split.setHoldingPriority(NSLayoutConstraint.Priority(251), forSubviewAt: 1)
        // At first the list takes two thirds, the query one; after that the query keeps the height it was given.
        needsInitialSplit = true
        split.delegate = self
        self.split = split

        let line = NSBox()
        line.boxType = .separator
        let grip = SidebarGrip()
        grip.resize = { [weak self] width in self?.resize?(width) }
        for view in [title, closeButton, split, line, grip] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            line.leadingAnchor.constraint(equalTo: leadingAnchor),
            line.topAnchor.constraint(equalTo: topAnchor),
            line.bottomAnchor.constraint(equalTo: bottomAnchor),
            line.widthAnchor.constraint(equalToConstant: 1),
            grip.leadingAnchor.constraint(equalTo: leadingAnchor, constant: -3),
            grip.topAnchor.constraint(equalTo: topAnchor),
            grip.bottomAnchor.constraint(equalTo: bottomAnchor),
            grip.widthAnchor.constraint(equalToConstant: 7),
            title.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 14),
            title.topAnchor.constraint(equalTo: topAnchor, constant: 8),
            closeButton.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -10),
            closeButton.centerYAnchor.constraint(equalTo: title.centerYAnchor),
            split.topAnchor.constraint(equalTo: title.bottomAnchor, constant: 6),
            split.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 1),
            split.trailingAnchor.constraint(equalTo: trailingAnchor),
            split.bottomAnchor.constraint(equalTo: bottomAnchor),
        ])
    }

    /// Once the sidebar has its place in the window: the query gets the height it had, or a third at first.
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        guard window != nil, needsInitialSplit else { return }
        DispatchQueue.main.async { [weak self] in self?.placeDivider() }
    }

    private func placeDivider() {
        guard needsInitialSplit, let split else { return }
        split.layoutSubtreeIfNeeded()
        guard split.bounds.height > 200 else { return }
        needsInitialSplit = false
        let stored = UserDefaults.standard.double(forKey: Self.queryHeightKey)
        let query = stored >= 120 ? min(stored, split.bounds.height - 90) : split.bounds.height / 3
        split.setPosition((split.bounds.height - query).rounded(), ofDividerAt: 0)
    }

    private static let queryHeightKey = "SQLQueryHeightDragged"

    func splitViewDidResizeSubviews(_ notification: Notification) {
        // Only what the user drags counts, not what the layout does.
        guard !needsInitialSplit, NSApp.currentEvent?.type == .leftMouseDragged, let split, split.subviews.count == 2,
              split.subviews[1].frame.height >= 120 else { return }
        UserDefaults.standard.set(split.subviews[1].frame.height, forKey: Self.queryHeightKey)
    }

    @objc private func clearPressed() {
        let whole = NSRange(location: 0, length: (editor.string as NSString).length)
        window?.makeFirstResponder(editor)
        if editor.shouldChangeText(in: whole, replacementString: "") {
            editor.replaceCharacters(in: whole, with: "")
            editor.didChangeText()
        }
    }

    @objc private func pastePressed() {
        window?.makeFirstResponder(editor)
        editor.paste(nil)
    }

    // MARK: History

    private static let historyKey = "SQLHistory"
    private static let historyLimit = 50

    static var history: [String] { UserDefaults.standard.stringArray(forKey: historyKey) ?? [] }

    /// Puts a query at the top of the list of earlier ones; the same query is kept once.
    static func remember(_ query: String) {
        var list = history.filter { $0 != query }
        list.insert(query, at: 0)
        UserDefaults.standard.set(Array(list.prefix(historyLimit)), forKey: historyKey)
    }

    @objc private func historyPressed() {
        let menu = NSMenu()
        let list = Self.history
        if list.isEmpty {
            let item = NSMenuItem(title: String(localized: "Noch keine Abfragen"), action: nil, keyEquivalent: "")
            item.isEnabled = false
            menu.addItem(item)
        }
        for query in list {
            let line = query.split(whereSeparator: \.isNewline).map { $0.trimmingCharacters(in: .whitespaces) }.joined(separator: " ")
            let item = NSMenuItem(title: line.count > 60 ? String(line.prefix(60)) + "…" : line, action: #selector(historyChosen(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = query
            item.toolTip = query
            menu.addItem(item)
        }
        if !list.isEmpty {
            menu.addItem(.separator())
            let clear = NSMenuItem(title: String(localized: "Verlauf löschen"), action: #selector(historyCleared), keyEquivalent: "")
            clear.target = self
            menu.addItem(clear)
        }
        menu.popUp(positioning: nil, at: NSPoint(x: 0, y: historyButton.bounds.height + 4), in: historyButton)
    }

    @objc private func historyChosen(_ item: NSMenuItem) {
        guard let query = item.representedObject as? String else { return }
        let whole = NSRange(location: 0, length: (editor.string as NSString).length)
        window?.makeFirstResponder(editor)
        if editor.shouldChangeText(in: whole, replacementString: query) {
            editor.replaceCharacters(in: whole, with: query)
            editor.didChangeText()
        }
    }

    @objc private func historyCleared() { UserDefaults.standard.removeObject(forKey: Self.historyKey) }

    @objc private func closePressed() { close?() }

    @objc private func runPressed() {
        if isRunning { return stop?() ?? () }
        let text = editor.string.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return show(String(localized: "Gib eine Abfrage ein."), isError: true) }
        Self.remember(text)
        run?(text)
    }

    private func showRunButton() {
        runButton.title = isRunning ? String(localized: "Stopp") : String(localized: "Ausführen")
        runButton.image = NSImage(systemSymbolName: isRunning ? "stop.fill" : "play.fill", accessibilityDescription: nil)
        runButton.imagePosition = .imageLeading
    }

    // MARK: State

    func setRunning(_ running: Bool) {
        isRunning = running
        showRunButton()
        if running {
            spinner.startAnimation(nil)
            show("", isError: false)
        } else {
            spinner.stopAnimation(nil)
        }
    }

    /// `detail` is what the tooltip says instead of the text itself, such as the English original of an error.
    func show(_ text: String, isError: Bool, detail: String? = nil) {
        message.stringValue = text
        message.toolTip = text.isEmpty ? nil : detail.map { "\(text)\n\($0)" } ?? text
        message.textColor = isError ? .systemRed : .secondaryLabelColor
    }

    /// Puts text into the question where the cursor is.
    func insertText(_ text: String, isColumn: Bool = false) {
        window?.makeFirstResponder(editor)
        let range = editor.selectedRange()
        let (before, after) = SQLQueryText.separators(in: editor.string, replacing: range, isColumn: isColumn)
        editor.insertText(before + text + after, replacementRange: range)
    }

    // MARK: List

    func setEntries(_ new: [SQLEntry]) {
        // What was open stays open; the table of this window is open at first.
        for case let entry as SQLEntry in (0..<outline.numberOfRows).compactMap({ outline.item(atRow: $0) }) where outline.isItemExpanded(entry) {
            expanded.insert(entry.title)
        }
        entries = new
        knownNames = Set(new.flatMap { [$0] + $0.children }.flatMap { [$0.title] + [$0.alternative].compactMap { $0 } }.map(SQLNames.fold))
        columnsOf = Dictionary(new.flatMap { entry in ([entry.title] + [entry.alternative].compactMap { $0 }).map { (SQLNames.fold($0), entry.children.map(\.title)) } },
                               uniquingKeysWith: { first, _ in first })
        colorQuery()
        outline.reloadData()
        for entry in new where (isFirstList && entry === new.first) || expanded.contains(entry.title) { outline.expandItem(entry) }
        isFirstList = false
    }

    func outlineView(_ outlineView: NSOutlineView, numberOfChildrenOfItem item: Any?) -> Int {
        (item as? SQLEntry)?.children.count ?? entries.count
    }

    func outlineView(_ outlineView: NSOutlineView, child index: Int, ofItem item: Any?) -> Any {
        (item as? SQLEntry)?.children[index] ?? entries[index]
    }

    func outlineView(_ outlineView: NSOutlineView, isItemExpandable item: Any) -> Bool {
        !((item as? SQLEntry)?.children.isEmpty ?? true)
    }

    func outlineView(_ outlineView: NSOutlineView, viewFor tableColumn: NSTableColumn?, item: Any) -> NSView? {
        guard let entry = item as? SQLEntry else { return nil }
        let id = NSUserInterfaceItemIdentifier("cell")
        let cell = outlineView.makeView(withIdentifier: id, owner: self) as? NSTableCellView ?? {
            let cell = NSTableCellView()
            cell.identifier = id
            let field = NSTextField(labelWithString: "")
            field.lineBreakMode = .byTruncatingTail
            field.translatesAutoresizingMaskIntoConstraints = false
            cell.addSubview(field)
            cell.textField = field
            NSLayoutConstraint.activate([
                field.leadingAnchor.constraint(equalTo: cell.leadingAnchor, constant: 2),
                field.trailingAnchor.constraint(equalTo: cell.trailingAnchor, constant: -2),
                field.centerYAnchor.constraint(equalTo: cell.centerYAnchor),
            ])
            return cell
        }()
        let text = NSMutableAttributedString(string: entry.title, attributes: [
            .font: NSFont.monospacedSystemFont(ofSize: 12, weight: entry.documentID == nil ? .regular : .medium),
        ])
        if !entry.detail.isEmpty {
            text.append(NSAttributedString(string: "  " + entry.detail, attributes: [
                .font: NSFont.systemFont(ofSize: 11), .foregroundColor: NSColor.secondaryLabelColor,
            ]))
        }
        cell.textField?.attributedStringValue = text
        cell.toolTip = entry.tooltip
        return cell
    }

    @objc private func insertEntry() {
        guard let entry = outline.item(atRow: outline.clickedRow) as? SQLEntry else { return }
        insertText(entry.insert, isColumn: entry.isColumn)
    }

    // MARK: Menu

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        guard outline.clickedRow >= 0, let entry = outline.item(atRow: outline.clickedRow) as? SQLEntry, entry.documentID != nil else { return }
        let item = NSMenuItem(title: String(localized: "Alias festlegen …"), action: #selector(chooseAlias(_:)), keyEquivalent: "")
        item.target = self
        item.representedObject = entry
        menu.addItem(item)
    }

    @objc private func chooseAlias(_ sender: NSMenuItem) {
        if let id = (sender.representedObject as? SQLEntry)?.documentID { aliasRequested?(id) }
    }
}

/// The edge of the sidebar that can be dragged to change its width.
private final class SidebarGrip: NSView {
    var resize: ((CGFloat) -> Void)?

    override func resetCursorRects() { addCursorRect(bounds, cursor: .resizeLeftRight) }

    override func mouseDown(with event: NSEvent) {}

    override func mouseDragged(with event: NSEvent) {
        guard let content = superview?.superview else { return }
        let point = content.convert(event.locationInWindow, from: nil)
        resize?(content.bounds.width - point.x)
    }
}

/// The field for the query; while it is empty, it says what it is for.
private final class QueryTextView: NSTextView {
    /// The word before the cursor, with underscores and digits; names such as `Artikel_Nr` stay whole.
    override var rangeForUserCompletion: NSRange {
        let text = string as NSString
        let end = selectedRange().location
        guard selectedRange().length == 0, end <= text.length else { return NSRange(location: NSNotFound, length: 0) }
        var start = end
        while start > 0, SQLQueryText.isWordPart(text.character(at: start - 1)) { start -= 1 }
        return NSRange(location: start, length: end - start)
    }

    override func draw(_ dirtyRect: NSRect) {
        super.draw(dirtyRect)
        guard string.isEmpty, !hasMarkedText() else { return }
        let hint = NSAttributedString(string: String(localized: "SQL-Abfrage eingeben …"), attributes: [
            .font: NSFont.monospacedSystemFont(ofSize: 12, weight: .regular), .foregroundColor: NSColor.placeholderTextColor,
        ])
        hint.draw(at: NSPoint(x: textContainerInset.width + (textContainer?.lineFragmentPadding ?? 0), y: textContainerInset.height))
    }

    override func didChangeText() {
        super.didChangeText()
        needsDisplay = true
    }
}

enum SQLQueryText {
    /// What belongs around a name that is put into the query at the cursor: a blank, or in a list of columns
    /// (after SELECT, GROUP BY, ORDER BY) a comma and a blank; a blank after it too when a word follows.
    static func separators(in text: String, replacing range: NSRange, isColumn: Bool) -> (before: String, after: String) {
        let source = text as NSString
        let start = min(range.location, source.length)
        let head = source.substring(to: start)
        var before = ""
        if let last = head.unicodeScalars.last {
            let c = last.value
            let wordLike = (c < 65536 && isWordPart(unichar(c))) || c == 34 || c == 41 || c == 39 || c == 96
            if wordLike {
                before = isColumn && inColumnList(head) ? ", " : " "
            } else if c == 44 || c == 61 || c == 60 || c == 62 || c == 43 || c == 45 || c == 42 || c == 47 {
                before = " "
            }
        }
        let tailStart = min(source.length, range.location + range.length)
        let after = tailStart < source.length && isWordPart(source.character(at: tailStart)) ? " " : ""
        return (before, after)
    }

    /// Whether the cursor is in a list of columns, and the word before it is a name, not a keyword.
    private static func inColumnList(_ head: String) -> Bool {
        let words = head.split { !(($0.isLetter || $0.isNumber || $0 == "_")) }.map { $0.lowercased() }
        guard let last = words.last, !SQLNames.isKeyword(last) || last == "key" else {
            return head.last == ")" && lastClauseIsList(words)
        }
        return lastClauseIsList(words)
    }

    private static func lastClauseIsList(_ words: [String]) -> Bool {
        let marks: Set = ["select", "from", "where", "group", "order", "having", "join", "on", "limit", "set", "by"]
        guard let index = words.lastIndex(where: { marks.contains($0) }) else { return false }
        switch words[index] {
        case "select": return true
        case "by": return index > 0 && (words[index - 1] == "group" || words[index - 1] == "order")
        default: return false
        }
    }

    static func isWordPart(_ c: unichar) -> Bool {
        (c >= 48 && c <= 57) || (c >= 65 && c <= 90) || (c >= 97 && c <= 122) || c == 95 || c >= 128
    }
}
