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

/// A script of the user's from the folder macOS keeps for the app's scripts
/// (~/Library/Application Scripts/<bundle id>/). It may be written in any language that runs on
/// the Mac; it gets a table as text on its standard input and gives a table back on its standard output.
///
/// Up to three lines near the top, in whatever comment syntax, say what goes in and what happens with
/// the result:
///
///     # @input selection         selection, rows, columns, table, visible, none
///     # @output replace-selection replace-selection, replace-table, append-rows, insert-column, new-table, copy, none
///     # @format csv              csv (with the delimiter of the file), tsv
///
/// Without them a script is a filter: the selected cells go in and are replaced by what comes out
/// (with the whole table as the input, the whole table is replaced). The script runs outside the
/// sandbox, as the user's own program.
struct UserScript {
    enum Input: String {
        case selection, rows, columns, table, visible, none
    }

    enum Output: String {
        case replaceSelection = "replace-selection", replaceTable = "replace-table", newTable = "new-table", copy, none
        case appendRows = "append-rows", insertColumn = "insert-column"
    }

    enum Format: String {
        case csv, tsv
    }

    let url: URL
    var input = Input.selection
    var output: Output?
    var format = Format.csv

    /// What happens with the result when the script does not say.
    var effectiveOutput: Output { output ?? (input == .table ? .replaceTable : .replaceSelection) }

    /// The name in the menu: the file name without extension and without a leading number,
    /// which only orders the scripts ("01 Sort.sh" is "Sort").
    var name: String { Self.displayName(of: url) }

    init(url: URL) {
        // The header is near the top; a large script is not read as a whole.
        var head = ""
        if let handle = try? FileHandle(forReadingFrom: url) {
            head = String(decoding: (try? handle.read(upToCount: 4096)) ?? Data(), as: UTF8.self)
            try? handle.close()
        }
        self.init(url: url, header: head)
    }

    /// For the tests and for `init(url:)`: the settings in the first lines of a text.
    init(url: URL, header head: String) {
        self.url = url
        for line in head.split(separator: "\n").prefix(30) {
            if let value = Self.value(of: "@input", in: line), let input = Input(rawValue: value) { self.input = input }
            if let value = Self.value(of: "@output", in: line), let output = Output(rawValue: value) { self.output = output }
            if let value = Self.value(of: "@format", in: line), let format = Format(rawValue: value) { self.format = format }
        }
    }

    private static func value(of key: String, in line: Substring) -> String? {
        guard let range = line.range(of: key) else { return nil }
        let rest = line[range.upperBound...].drop { $0 == " " || $0 == ":" || $0 == "=" || $0 == "\t" }
        let value = rest.prefix { $0.isLetter || $0 == "-" }
        return value.isEmpty ? nil : value.lowercased()
    }

    static func displayName(of url: URL) -> String {
        let base = url.deletingPathExtension().lastPathComponent
        let digits = base.prefix { $0.isNumber }
        guard !digits.isEmpty else { return base }
        let rest = base.dropFirst(digits.count).drop { $0 == " " || $0 == "-" || $0 == "_" || $0 == "." }
        return rest.isEmpty ? base : String(rest)
    }

    // MARK: - Text and table

    /// The delimiter the script sees: that of the file for CSV, a tab for TSV.
    func delimiter(of document: CSVDocument) -> UInt8 {
        format == .tsv ? CSV.tab : document.delimiter
    }

    /// The table as the script reads it: one line for each row, quotes where the format needs them.
    func text(of block: [[String]], delimiter: UInt8) -> String {
        CSV.serialize(block, delimiter: delimiter, lineEnding: "\n", endsWithNewline: true)
    }

    /// What the script wrote, as rows. A line break at the end does not make another row.
    func block(from output: String, delimiter: UInt8) -> [[String]] {
        var bytes = Array(output.utf8)
        // A byte order mark would stick to the first cell.
        if bytes.starts(with: [0xEF, 0xBB, 0xBF]) { bytes.removeFirst(3) }
        guard bytes.contains(where: { !($0 == 10 || $0 == 13 || $0 == 32) }) else { return [] }
        return CSV.parse(bytes, delimiter: delimiter)
    }

    // MARK: - The folder

    /// The folder for the scripts; macOS creates it with the app's container. The app may read
    /// it but not write to it, except where the user allows it in an open panel.
    static var folder: URL? {
        try? FileManager.default.url(for: .applicationScriptsDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
    }

    /// The entries of a folder in the order of their names, as the Finder sorts them; hidden
    /// files are left out.
    static func contents(of folder: URL) -> [URL] {
        let urls = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.isDirectoryKey],
                                                                 options: [.skipsHiddenFiles])) ?? []
        return urls.sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
    }

    // MARK: - Running

    struct Failure: Error {
        let message: String
    }

    /// Runs the script with the input on its standard input; calls back on the main thread with
    /// its standard output, or what went wrong.
    func run(input: String?, arguments: [String], completion: @escaping (Result<String, Failure>) -> Void) {
        guard FileManager.default.isExecutableFile(atPath: url.path) else {
            return completion(.failure(Failure(message: String(localized: "Die Datei ist nicht ausführbar. Im Terminal macht „chmod +x“ sie dazu."))))
        }
        let task: NSUserUnixTask
        do {
            task = try NSUserUnixTask(url: url)
        } catch {
            return completion(.failure(Failure(message: error.localizedDescription)))
        }
        let inPipe = Pipe(), outPipe = Pipe(), errPipe = Pipe()
        task.standardInput = inPipe.fileHandleForReading
        task.standardOutput = outPipe.fileHandleForWriting
        task.standardError = errPipe.fileHandleForWriting
        // A script that does not read its input closes the pipe; that must not end the app.
        _ = fcntl(inPipe.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)

        // Output is read while the script runs, so a long one does not fill the pipe and wait.
        let group = DispatchGroup()
        var output = Data(), errors = Data()
        DispatchQueue.global(qos: .userInitiated).async(group: group) {
            output = (try? outPipe.fileHandleForReading.readToEnd()) ?? Data()
        }
        DispatchQueue.global(qos: .userInitiated).async(group: group) {
            errors = (try? errPipe.fileHandleForReading.readToEnd()) ?? Data()
        }

        task.execute(withArguments: arguments) { error in
            // The script has ended; with these ends closed, the reading above comes to an end.
            try? outPipe.fileHandleForWriting.close()
            try? errPipe.fileHandleForWriting.close()
            try? inPipe.fileHandleForReading.close()
            group.notify(queue: .main) {
                let errorText = String(decoding: errors, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
                if let error {
                    let message = errorText.isEmpty ? error.localizedDescription : errorText
                    completion(.failure(Failure(message: String(message.prefix(2000)))))
                } else {
                    completion(.success(String(decoding: output, as: UTF8.self)))
                }
            }
        }

        DispatchQueue.global(qos: .userInitiated).async {
            if let input { try? inPipe.fileHandleForWriting.write(contentsOf: Data(input.utf8)) }
            try? inPipe.fileHandleForWriting.close()
        }
    }

    // MARK: - Examples

    /// Small scripts that show the ways of working, in the language of the app.
    static var examples: [(name: String, text: String)] {
        let german = Locale.preferredLanguages.first?.hasPrefix("de") ?? true
        if german {
            return [
                ("01 Spalte in Großbuchstaben.sh", """
                #!/bin/zsh
                # Schreibt die ausgewählten Spalten in Großbuchstaben, die Kopfzeile bleibt.
                # @input columns
                # @output replace-selection
                # @format tsv
                # Der vierte Wert, den Semikolon mitgibt, sagt, ob es eine Kopfzeile gibt (1 oder 0).
                H="$4" perl -CSD -ne 'print(($. == 1 && $ENV{H} eq "1") ? $_ : uc($_))'

                """),
                ("02 Transponieren.sh", """
                #!/bin/zsh
                # Vertauscht Zeilen und Spalten; das Ergebnis öffnet als neue Tabelle.
                # @input table
                # @output new-table
                # @format tsv
                awk -F'\\t' '{ for (i = 1; i <= NF; i++) a[NR, i] = $i; if (NF > n) n = NF; r = NR }
                END { for (i = 1; i <= n; i++) { s = ""; for (j = 1; j <= r; j++) s = s (j > 1 ? "\\t" : "") a[j, i]; print s } }'

                """),
                ("03 Doppelte Zeilen entfernen.sh", """
                #!/bin/zsh
                # Behält von gleichen Zeilen nur die erste; die Tabelle wird ersetzt.
                # @input table
                # @output replace-table
                # @format tsv
                awk '!seen[$0]++'

                """),
            ]
        }
        return [
            ("01 Column to Uppercase.sh", """
            #!/bin/zsh
            # Writes the selected columns in capitals; the header row stays.
            # @input columns
            # @output replace-selection
            # @format tsv
            # The fourth value Semikolon passes says whether there is a header row (1 or 0).
            H="$4" perl -CSD -ne 'print(($. == 1 && $ENV{H} eq "1") ? $_ : uc($_))'

            """),
            ("02 Transpose.sh", """
            #!/bin/zsh
            # Swaps rows and columns; the result opens as a new table.
            # @input table
            # @output new-table
            # @format tsv
            awk -F'\\t' '{ for (i = 1; i <= NF; i++) a[NR, i] = $i; if (NF > n) n = NF; r = NR }
            END { for (i = 1; i <= n; i++) { s = ""; for (j = 1; j <= r; j++) s = s (j > 1 ? "\\t" : "") a[j, i]; print s } }'

            """),
            ("03 Remove Duplicate Rows.sh", """
            #!/bin/zsh
            # Keeps only the first of equal rows; the table is replaced.
            # @input table
            # @output replace-table
            # @format tsv
            awk '!seen[$0]++'

            """),
        ]
    }
}

/// The Scripts menu: read anew each time it opens, so new scripts appear without a restart.
/// Folders become submenus.
final class UserScriptsMenu: NSObject, NSMenuDelegate {
    static let shared = UserScriptsMenu()

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if let folder = UserScript.folder {
            add(folder, to: menu, depth: 0)
        }
        if menu.items.isEmpty {
            let empty = NSMenuItem(title: String(localized: "Keine Skripte"), action: nil, keyEquivalent: "")
            empty.isEnabled = false
            menu.addItem(empty)
        }
        menu.addItem(.separator())
        menu.addItem(NSMenuItem(title: String(localized: "Skriptordner öffnen"), action: #selector(openFolder(_:)), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: String(localized: "Beispielskripte installieren …"), action: #selector(installExamples(_:)), keyEquivalent: ""))
        for item in menu.items.suffix(2) { item.target = self }
    }

    private func add(_ folder: URL, to menu: NSMenu, depth: Int) {
        for url in UserScript.contents(of: folder) {
            let isFolder = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) ?? false
            if isFolder {
                guard depth < 3 else { continue }
                let submenu = NSMenu(title: UserScript.displayName(of: url))
                add(url, to: submenu, depth: depth + 1)
                guard !submenu.items.isEmpty else { continue }
                let item = NSMenuItem(title: submenu.title, action: nil, keyEquivalent: "")
                item.submenu = submenu
                menu.addItem(item)
            } else {
                let item = NSMenuItem(title: UserScript.displayName(of: url), action: #selector(TableWindowController.runUserScript(_:)), keyEquivalent: "")
                item.representedObject = url
                menu.addItem(item)
            }
        }
    }

    @objc func openFolder(_ sender: Any?) {
        guard let folder = UserScript.folder else { return NSSound.beep() }
        NSWorkspace.shared.open(folder)
    }

    /// The app may write to the scripts folder only where the user allows it, by choosing the
    /// folder in an open panel.
    @objc func installExamples(_ sender: Any?) {
        guard let folder = UserScript.folder else { return NSSound.beep() }
        let panel = NSOpenPanel()
        panel.directoryURL = folder
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = false
        panel.prompt = String(localized: "Installieren")
        panel.message = String(localized: "Die Beispielskripte kommen in den Skriptordner. Bestätige ihn mit „Installieren“.")
        guard panel.runModal() == .OK, let chosen = panel.url else { return }
        guard chosen.standardizedFileURL.path == folder.standardizedFileURL.path else {
            let alert = NSAlert()
            alert.messageText = String(localized: "Das ist nicht der Skriptordner.")
            alert.informativeText = String(localized: "Skripte findet Semikolon nur in \(folder.path).")
            alert.runModal()
            return
        }
        var failed: [String] = []
        for (name, text) in UserScript.examples {
            let url = chosen.appendingPathComponent(name)
            guard !FileManager.default.fileExists(atPath: url.path) else { continue }
            do {
                try text.write(to: url, atomically: true, encoding: .utf8)
                try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
            } catch {
                failed.append(name)
            }
        }
        if !failed.isEmpty {
            let alert = NSAlert()
            alert.messageText = String(localized: "Nicht alle Beispielskripte ließen sich anlegen.")
            alert.informativeText = failed.joined(separator: "\n")
            alert.runModal()
        }
    }
}

extension TableWindowController {
    /// Runs a script from the Scripts menu on this table.
    @objc func runUserScript(_ sender: NSMenuItem) {
        guard let url = sender.representedObject as? URL, let document = csvDocument, let sheet else { return }
        sheet.commitEditing()
        let script = UserScript(url: url)
        let delimiter = script.delimiter(of: document)
        let block = sheet.scriptBlock(for: script.input)
        let input = block.map { script.text(of: $0, delimiter: delimiter) }
        let revision = document.revision
        let focus = sheet.selection.focus
        let record = sheet.record(ofRow: focus.row)
        // The path of the file (empty if it has none), row and column of the cell with the focus counted from 1
        // in the file as it is with the header row, whether there is a header row (1 or 0), and the delimiter.
        let arguments = [document.fileURL?.path ?? "", String(record + 1), String(focus.column + 1),
                         document.hasHeaderRow ? "1" : "0", String(UnicodeScalar(delimiter))]

        // A script that takes long gets a panel with a button; the window waits meanwhile.
        final class Run {
            var cancelled = false
            var finished = false
            var panel: ProgressPanel?
        }
        let run = Run()
        DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
            guard let self, !run.finished, let window = self.window else { return }
            let panel = ProgressPanel(String(localized: "Das Skript „\(script.name)“ läuft …"), cancel: { [weak run] in
                guard let run else { return }
                run.cancelled = true
                run.panel?.close()
                run.panel = nil
            })
            run.panel = panel
            panel.begin(on: window)
        }
        script.run(input: input, arguments: arguments) { [weak self, weak document] result in
            run.finished = true
            run.panel?.close()
            run.panel = nil
            guard !run.cancelled, let self, let document else { return }
            switch result {
            case .failure(let failure):
                self.showScriptAlert(String(localized: "Das Skript „\(script.name)“ ist fehlgeschlagen."), failure.message)
            case .success(let output):
                self.finish(script, output: output, delimiter: delimiter, document: document, revision: revision)
            }
        }
    }

    private func finish(_ script: UserScript, output text: String, delimiter: UInt8, document: CSVDocument, revision: Int) {
        let rows = script.block(from: text, delimiter: delimiter)
        let output = script.effectiveOutput
        let title = String(localized: "Skript: \(script.name)")
        switch output {
        case .none:
            return
        case .copy:
            guard !rows.isEmpty else { return showScriptAlert(String(localized: "Das Skript „\(script.name)“ hat nichts zurückgegeben."), "") }
            Clipboard.write(rows, delimiter: document.copyDelimiter)
        case .newTable:
            guard !rows.isEmpty else { return showScriptAlert(String(localized: "Das Skript „\(script.name)“ hat nichts zurückgegeben."), "") }
            openScriptResult(rows, named: script.name, like: document)
        case .replaceSelection, .replaceTable, .appendRows, .insertColumn:
            guard !rows.isEmpty else {
                return showScriptAlert(String(localized: "Das Skript „\(script.name)“ hat nichts zurückgegeben."),
                                       String(localized: "Die Tabelle bleibt, wie sie war."))
            }
            guard document.revision == revision else {
                let alert = NSAlert()
                alert.messageText = String(localized: "Die Tabelle hat sich geändert, während „\(script.name)“ lief.")
                alert.informativeText = String(localized: "Das Ergebnis wurde deshalb nicht eingesetzt.")
                alert.addButton(withTitle: String(localized: "In neuer Tabelle öffnen"))
                alert.addButton(withTitle: String(localized: "Verwerfen"))
                guard let window else { return }
                alert.beginSheetModal(for: window) { [weak self] response in
                    if response == .alertFirstButtonReturn { self?.openScriptResult(rows, named: script.name, like: document) }
                }
                return
            }
            switch output {
            case .replaceTable: document.replaceTable(rows, actionName: title)
            case .appendRows: document.appendRows(rows, actionName: title)
            case .insertColumn: sheet?.insertScriptColumns(rows, input: script.input, actionName: title)
            default: sheet?.placeScriptResult(rows, input: script.input, actionName: title)
            }
            window?.makeFirstResponder(sheet?.cellsView)
        }
    }

    /// The first row of what the script wrote is the header of a new table.
    private func openScriptResult(_ rows: [[String]], named name: String, like document: CSVDocument) {
        let base = (document.displayName as NSString).deletingPathExtension
        let result = CSVDocument.result(header: rows[0], rows: Array(rows.dropFirst()), title: "\(name) – \(base)", like: document)
        NSDocumentController.shared.addDocument(result)
        result.makeWindowControllers()
        result.showWindows()
        if !SQLResults.closesWithoutAsking { result.updateChangeCount(.changeDone) }
    }

    private func showScriptAlert(_ message: String, _ information: String) {
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = message
        alert.informativeText = information
        if let window { alert.beginSheetModal(for: window) } else { alert.runModal() }
    }
}
