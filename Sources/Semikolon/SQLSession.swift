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

import Foundation
import SQLite3

/// Names that can be written in SQL without quotes, the same in every language.
enum SQLNames {
    /// Letters, digits and underscores; anything else between them becomes one underscore. Empty if nothing
    /// of the text is left. A name that SQL would take for a keyword or a number gets an underscore.
    static func identifier(_ text: String) -> String {
        var result = ""
        var gap = false
        for character in text.trimmingCharacters(in: .whitespacesAndNewlines) {
            if character.isLetter || character.isNumber || character == "_" {
                if gap, !result.isEmpty { result.append("_") }
                gap = false
                result.append(character)
            } else {
                gap = true
            }
        }
        if result.isEmpty { return "" }
        if let first = result.unicodeScalars.first, first.value >= 48, first.value <= 57 { result = "_" + result }
        if isKeyword(result) { result += "_" }
        return result
    }

    static func isKeyword(_ name: String) -> Bool {
        sqlite3_keyword_check(name, Int32(name.utf8.count)) != 0 || ["rowid", "oid", "_rowid_"].contains(fold(name))
    }

    /// SQL treats the names as equal when only the case of ASCII letters differs.
    static func fold(_ name: String) -> String {
        String(String.UnicodeScalarView(name.unicodeScalars.map { $0.value >= 65 && $0.value <= 90 ? Unicode.Scalar($0.value + 32)! : $0 }))
    }

    /// The names, with a number added where one came before.
    static func unique(_ names: [String]) -> [String] {
        var seen = Set<String>()
        return names.map { name in
            var candidate = name
            var number = 2
            while seen.contains(fold(candidate)) {
                candidate = "\(name)_\(number)"
                number += 1
            }
            seen.insert(fold(candidate))
            return candidate
        }
    }

    /// The names of the columns of a table: those of the header, or `column1`, `column2` … where it has none.
    static func columns(header: [String], count: Int) -> [(name: String, original: String)] {
        let originals = (0..<count).map { $0 < header.count ? header[$0] : "" }
        let named = originals.enumerated().map { index, text -> String in
            let name = identifier(text)
            return name.isEmpty ? "column\(index + 1)" : name
        }
        return Array(zip(unique(named), originals).map { ($0, $1) })
    }
}

extension CSVDocument {
    /// The name SQL knows the table by when it is not the one of the window: its alias, else the name of the file.
    var sqlName: String {
        if let url = fileURL, let alias = FileMemory.alias(of: url) { return alias }
        let name = SQLNames.identifier((displayName as NSString).deletingPathExtension)
        return name.isEmpty ? "table1" : name
    }

    func sqlSource(named name: String, alsoCalled: String? = nil, isWritable: Bool = false) -> SQLSession.Source {
        SQLSession.Source(id: ObjectIdentifier(self), name: name, file: displayName, rows: rows, columnCount: columnCount,
                          hasHeader: hasHeaderRow, revision: revision, alsoCalled: alsoCalled, isWritable: isWritable)
    }
}

/// Lets SQL ask questions of open tables. Each table is copied into an SQLite database in memory, once,
/// and again when it was edited; nothing of this touches a file.
final class SQLSession {
    enum Kind { case integer, real, text }

    struct Column {
        let name: String
        let original: String
        let kind: Kind
    }

    struct Table {
        let name: String
        let file: String
        let columns: [Column]
        let rows: Int
        let decimalComma: Bool
    }

    /// What a table looked like when the question was asked; the documents themselves stay on the main thread.
    struct Source {
        let id: ObjectIdentifier
        let name: String
        let file: String
        let rows: [[String]]
        let columnCount: Int
        let hasHeader: Bool
        let revision: Int
        /// A second name for the same table (`data` for the table of the window); it is made when a question uses it.
        var alsoCalled: String? = nil
        /// Only the table of the window can be changed by UPDATE and DELETE.
        var isWritable = false
    }

    /// What an UPDATE or DELETE would do to the table; it is the document that makes it happen.
    struct Edit {
        enum Kind { case update, delete, insert }
        let kind: Kind
        /// Indexes into the rows of the document, the header included.
        let cells: [(record: Int, column: Int, value: String)]
        let deleted: [Int]
        /// New rows, which are put at the end of the table.
        let inserted: [[String]]
        /// How many rows the statement matched.
        let matched: Int
        let revision: Int
        let seconds: Double
    }

    enum Outcome {
        case table(header: [String], rows: [[String]], seconds: Double)
        case edit(Edit)
        case failure(String)
    }

    private struct Loaded {
        let id: ObjectIdentifier
        let revision: Int
        let hasHeader: Bool
        let table: Table
        /// What the table was made of, to make the copy under its second name.
        let definition: [String]
        var copyName: String?
    }

    private let queue = DispatchQueue(label: "semikolon.sql", qos: .userInitiated)
    private var database: OpaquePointer?
    /// The English text of the last error that was translated.
    private var lastOriginal: String?
    /// By the name, without regard to case.
    private var loaded: [String: Loaded] = [:]

    deinit {
        if let database { sqlite3_close(database) }
    }

    /// The tables that are loaded now, with what is known about their columns.
    var tables: [Table] { queue.sync { snapshot() } }

    private func snapshot() -> [Table] { loaded.values.map(\.table).sorted { $0.name < $1.name } }

    /// Stops what is running.
    func interrupt() {
        if let database { sqlite3_interrupt(database) }
    }

    /// Answers on the main thread.
    func run(_ sql: String, sources: [Source], completion: @escaping (Outcome, [Table], String?) -> Void) {
        queue.async {
            self.lastOriginal = nil
            let outcome = self.execute(sql, sources: sources)
            let tables = self.snapshot()
            let original = self.lastOriginal
            DispatchQueue.main.async { completion(outcome, tables, original) }
        }
    }

    /// Loads a table, so that what is known about its columns can be shown.
    func load(_ sources: [Source], completion: @escaping ([Table]) -> Void) {
        queue.async {
            self.open()
            self.drop(staleAgainst: sources)
            for source in sources { self.load(source) }
            let tables = self.snapshot()
            DispatchQueue.main.async { completion(tables) }
        }
    }

    /// For the checks: the same, and waits.
    func runAndWait(_ sql: String, sources: [Source]) -> Outcome {
        queue.sync { execute(sql, sources: sources) }
    }

    // MARK: Opening and loading

    private func open() {
        guard database == nil else { return }
        sqlite3_open_v2(":memory:", &database, SQLITE_OPEN_READWRITE | SQLITE_OPEN_CREATE | SQLITE_OPEN_NOMUTEX, nil)
        // German order for text: umlauts next to their letters, upper and lower case next to each other.
        // NATSORT also ignores the case and puts numbers in text in their order (2 before 10).
        for (name, options) in [("GERMAN", String.CompareOptions()), ("NATSORT", [.caseInsensitive, .numeric])] {
            let box = Unmanaged.passRetained(Collation(options: options)).toOpaque()
            sqlite3_create_collation_v2(database, name, SQLITE_UTF8, box, { context, lengthA, bytesA, lengthB, bytesB in
                guard let context, let bytesA, let bytesB else { return 0 }
                let collation = Unmanaged<Collation>.fromOpaque(context).takeUnretainedValue()
                let a = String(decoding: UnsafeRawBufferPointer(start: bytesA, count: Int(lengthA)), as: UTF8.self)
                let b = String(decoding: UnsafeRawBufferPointer(start: bytesB, count: Int(lengthB)), as: UTF8.self)
                switch a.compare(b, options: collation.options, range: nil, locale: SQLSession.german) {
                case .orderedAscending: return -1
                case .orderedDescending: return 1
                case .orderedSame: return 0
                }
            }, { context in
                if let context { Unmanaged<Collation>.fromOpaque(context).release() }
            })
        }
    }

    private final class Collation {
        let options: String.CompareOptions
        init(options: String.CompareOptions) { self.options = options }
    }

    static let german = Locale(identifier: "de_DE")

    private func execute(_ sql: String, sources: [Source]) -> Outcome {
        open()
        guard database != nil else { return .failure(String(localized: "Die Datenbank im Speicher ließ sich nicht öffnen.")) }
        drop(staleAgainst: sources)
        var attempts = 0
        while true {
            switch attempt(sql, sources: sources) {
            case .done(let outcome):
                return outcome
            case .missing(let name):
                attempts += 1
                let wanted = SQLNames.fold(name)
                let byName = sources.first { SQLNames.fold($0.name) == wanted }
                let byAlternative = sources.first { $0.alsoCalled.map(SQLNames.fold) == wanted }
                guard attempts <= 32, let source = byName ?? byAlternative else {
                    return .failure(String(localized: "Es gibt keine Tabelle „\(name)“."))
                }
                load(source)
                if byName == nil { copy(source) }
            }
        }
    }

    /// Tables whose document was edited or closed are forgotten; they are loaded again when a question needs them.
    private func drop(staleAgainst sources: [Source]) {
        for (key, entry) in loaded {
            let current = sources.first { SQLNames.fold($0.name) == key }
            if let current, current.id == entry.id, current.revision == entry.revision, current.hasHeader == entry.hasHeader { continue }
            dropTables(of: entry)
            loaded[key] = nil
        }
    }

    private func dropTables(of entry: Loaded) {
        sqlite3_exec(database, "DROP TABLE IF EXISTS \(quoted(entry.table.name))", nil, nil, nil)
        if let copy = entry.copyName { sqlite3_exec(database, "DROP TABLE IF EXISTS \(quoted(copy))", nil, nil, nil) }
    }

    /// The table once more under its second name, with the same row numbers; made only when a question asks for it.
    private func copy(_ source: Source) {
        let key = SQLNames.fold(source.name)
        guard let alias = source.alsoCalled, var entry = loaded[key], entry.copyName == nil else { return }
        let names = entry.table.columns.map { quoted($0.name) }.joined(separator: ", ")
        sqlite3_exec(database, "CREATE TABLE \(quoted(alias)) (\(entry.definition.joined(separator: ", ")))", nil, nil, nil)
        sqlite3_exec(database, "INSERT INTO \(quoted(alias)) (rowid, \(names)) SELECT rowid, \(names) FROM \(quoted(source.name))", nil, nil, nil)
        entry.copyName = alias
        loaded[key] = entry
    }

    private func quoted(_ name: String) -> String { "\"" + name.replacingOccurrences(of: "\"", with: "\"\"") + "\"" }

    private func load(_ source: Source) {
        let key = SQLNames.fold(source.name)
        if let entry = loaded[key], entry.id == source.id, entry.revision == source.revision, entry.hasHeader == source.hasHeader { return }
        if let old = loaded[key] { dropTables(of: old) }
        let body = source.rows.dropFirst(source.hasHeader ? 1 : 0)
        let names = SQLNames.columns(header: source.hasHeader ? source.rows.first ?? [] : [], count: source.columnCount)
        let kinds = Self.kinds(of: body, count: source.columnCount)
        let columns = zip(names, kinds).map { Column(name: $0.name, original: $0.original, kind: $1.kind) }
        let definition = zip(names, kinds).map { "\(quoted($0.name)) \($1.kind == .integer ? "INTEGER" : $1.kind == .real ? "REAL" : "TEXT COLLATE GERMAN")" }
        sqlite3_exec(database, "CREATE TABLE \(quoted(source.name)) (\(definition.joined(separator: ", ")))", nil, nil, nil)
        let marks = (1...max(1, source.columnCount)).map { "?\($0)" }.joined(separator: ",")
        var statement: OpaquePointer?
        sqlite3_exec(database, "BEGIN", nil, nil, nil)
        if sqlite3_prepare_v2(database, "INSERT INTO \(quoted(source.name)) VALUES (\(marks))", -1, &statement, nil) == SQLITE_OK {
            let transient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)
            for row in body {
                for column in 0..<source.columnCount {
                    let value = column < row.count ? row[column] : ""
                    let index = Int32(column + 1)
                    switch kinds[column].kind {
                    case .text:
                        sqlite3_bind_text(statement, index, value, -1, transient)
                    case .integer:
                        if value.isEmpty { sqlite3_bind_null(statement, index) } else { sqlite3_bind_int64(statement, index, Int64(value) ?? 0) }
                    case .real:
                        if value.isEmpty { sqlite3_bind_null(statement, index) }
                        else { sqlite3_bind_double(statement, index, Double(value.replacingOccurrences(of: ",", with: ".")) ?? 0) }
                    }
                }
                sqlite3_step(statement)
                sqlite3_reset(statement)
            }
        }
        sqlite3_finalize(statement)
        sqlite3_exec(database, "COMMIT", nil, nil, nil)
        let table = Table(name: source.name, file: source.file, columns: columns, rows: body.count,
                          decimalComma: kinds.contains { $0.comma })
        loaded[key] = Loaded(id: source.id, revision: source.revision, hasHeader: source.hasHeader, table: table, definition: definition)
    }

    // MARK: Types of columns

    private enum Shape { case integer, point, comma, text }

    /// What a value is: a whole number or a decimal number, written plainly (no leading zeros, no
    /// thousands separators, not too long), else text. That way a postal code like 01067 stays what it is.
    private static func shape(_ value: String) -> Shape {
        var iterator = value.utf8.makeIterator()
        var digits = 0
        var leadingZero = false
        var fraction = 0
        var separator: UInt8 = 0
        var negative = false
        var first = true
        while let byte = iterator.next() {
            if first, byte == UInt8(ascii: "-") { negative = true; first = false; continue }
            first = false
            if byte >= 48, byte <= 57 {
                if separator == 0 {
                    if digits == 0, byte == 48 { leadingZero = true } else if leadingZero { return .text }
                    digits += 1
                } else {
                    fraction += 1
                }
            } else if (byte == UInt8(ascii: ".") || byte == UInt8(ascii: ",")), separator == 0, digits > 0 {
                separator = byte
            } else {
                return .text
            }
        }
        guard digits > 0, digits <= 18, fraction <= 15 else { return .text }
        if separator != 0 {
            return fraction > 0 ? (separator == UInt8(ascii: ".") ? .point : .comma) : .text
        }
        if negative, leadingZero { return .text }
        return .integer
    }

    private static func kinds(of rows: ArraySlice<[String]>, count: Int) -> [(kind: Kind, comma: Bool)] {
        var text = [Bool](repeating: false, count: count)
        var point = [Bool](repeating: false, count: count)
        var comma = [Bool](repeating: false, count: count)
        var any = [Bool](repeating: false, count: count)
        for row in rows {
            for column in 0..<min(count, row.count) where !text[column] {
                let value = row[column]
                if value.isEmpty { continue }
                any[column] = true
                switch shape(value) {
                case .integer: break
                case .point: point[column] = true
                case .comma: comma[column] = true
                case .text: text[column] = true
                }
            }
        }
        return (0..<count).map { column in
            if text[column] || !any[column] || (point[column] && comma[column]) { return (.text, false) }
            if point[column] || comma[column] { return (.real, comma[column]) }
            return (.integer, false)
        }
    }

    // MARK: Running

    private enum Attempt {
        case done(Outcome)
        case missing(String)
    }

    /// What the authorizer lets through and what it saw.
    private final class Permission {
        /// The names, folded, of the table that may be changed.
        var writable = Set<String>()
        var kind: Edit.Kind?
        var target: String?
        var refusal: String?

        func reset(writable names: Set<String>) {
            writable = names
            kind = nil
            target = nil
            refusal = nil
        }
    }

    private let permission = Permission()
    private var writableSource: Source?

    /// Questions, and UPDATE and DELETE on the table of the window.
    private static let authorizer: @convention(c) (UnsafeMutableRawPointer?, Int32, UnsafePointer<CChar>?, UnsafePointer<CChar>?,
                                                  UnsafePointer<CChar>?, UnsafePointer<CChar>?) -> Int32 = { context, action, first, second, _, _ in
        switch action {
        case SQLITE_SELECT, SQLITE_READ, SQLITE_FUNCTION, SQLITE_RECURSIVE:
            return SQLITE_OK
        case SQLITE_UPDATE, SQLITE_DELETE, SQLITE_INSERT:
            guard let context, let first else { return SQLITE_DENY }
            let permission = Unmanaged<Permission>.fromOpaque(context).takeUnretainedValue()
            let table = String(cString: first)
            guard permission.writable.contains(SQLNames.fold(table)) else {
                permission.refusal = String(localized: "Geändert werden kann nur die Tabelle dieses Fensters.")
                return SQLITE_DENY
            }
            if action == SQLITE_UPDATE, let second, ["rowid", "oid", "_rowid_"].contains(String(cString: second).lowercased()) {
                permission.refusal = String(localized: "Die Zeilennummer (rowid) lässt sich nicht ändern.")
                return SQLITE_DENY
            }
            // What the statement does first is what it is; the check against the result catches the rest.
            if permission.kind == nil { permission.kind = action == SQLITE_UPDATE ? .update : action == SQLITE_DELETE ? .delete : .insert }
            permission.target = table
            return SQLITE_OK
        default:
            return SQLITE_DENY
        }
    }

    private func attempt(_ sql: String, sources: [Source]) -> Attempt {
        writableSource = sources.first { $0.isWritable }
        permission.reset(writable: Set(writableSource.map { [$0.name] + [$0.alsoCalled].compactMap { $0 } }?.map(SQLNames.fold) ?? []))
        sqlite3_set_authorizer(database, Self.authorizer, Unmanaged.passUnretained(permission).toOpaque())
        defer { sqlite3_set_authorizer(database, nil, nil) }
        let start = Date.now
        return sql.withCString { text -> Attempt in
            var pointer: UnsafePointer<CChar>? = text
            var outcome: Outcome?
            while let current = pointer, current.pointee != 0 {
                var statement: OpaquePointer?
                var next: UnsafePointer<CChar>?
                let code = sqlite3_prepare_v2(database, current, -1, &statement, &next)
                if code != SQLITE_OK { return failure(code) }
                pointer = next
                // A comment or nothing but blanks.
                guard let statement else { continue }
                defer { sqlite3_finalize(statement) }
                if outcome != nil { return .done(.failure(String(localized: "Es ist nur eine Anweisung auf einmal möglich."))) }
                let result = sqlite3_stmt_readonly(statement) == 0 ? write(statement, since: start) : read(statement, since: start)
                switch result {
                case .done(let value): outcome = value
                case .missing: return result
                }
            }
            return .done(outcome ?? .failure(String(localized: "Gib eine Abfrage ein.")))
        }
    }

    private func failure(_ code: Int32) -> Attempt {
        let message = String(cString: sqlite3_errmsg(database))
        if let range = message.range(of: "no such table: ") {
            var name = String(message[range.upperBound...])
            if name.hasPrefix("main.") { name.removeFirst(5) }
            return .missing(name)
        }
        if code == SQLITE_AUTH || message.contains("not authorized") {
            return .done(.failure(permission.refusal ?? String(localized: "In dieser Version sind SELECT, INSERT, UPDATE und DELETE möglich.")))
        }
        let translated = SQLErrors.localized(message)
        lastOriginal = translated.original
        return .done(.failure(translated.text))
    }

    /// Runs an UPDATE or DELETE and finds out what it did to the table, then takes it back: the document is
    /// changed, and the copy in the database is made again from it.
    private func write(_ statement: OpaquePointer, since start: Date) -> Attempt {
        guard let source = writableSource, let kind = permission.kind, let target = permission.target,
              let entry = loaded[SQLNames.fold(source.name)] else {
            return .done(.failure(String(localized: "In dieser Version sind SELECT, INSERT, UPDATE und DELETE möglich.")))
        }
        // The savepoint is ours, not the user's: it is made and taken back without the authorizer.
        sqlite3_set_authorizer(database, nil, nil)
        sqlite3_exec(database, "SAVEPOINT semikolon_write", nil, nil, nil)
        sqlite3_set_authorizer(database, Self.authorizer, Unmanaged.passUnretained(permission).toOpaque())
        defer {
            sqlite3_reset(statement)
            sqlite3_set_authorizer(database, nil, nil)
            sqlite3_exec(database, "ROLLBACK TO semikolon_write", nil, nil, nil)
            sqlite3_exec(database, "RELEASE semikolon_write", nil, nil, nil)
            sqlite3_set_authorizer(database, Self.authorizer, Unmanaged.passUnretained(permission).toOpaque())
        }
        let code = sqlite3_step(statement)
        guard code == SQLITE_DONE else {
            if code == SQLITE_INTERRUPT { return .done(.failure(String(localized: "Die Abfrage wurde abgebrochen."))) }
            return failure(code)
        }
        let matched = Int(sqlite3_changes(database))
        let offset = source.hasHeader ? 1 : 0
        let count = max(0, source.rows.count - offset)
        let columns = entry.table.columns
        let names = columns.map { quoted($0.name) }.joined(separator: ", ")
        var reading: OpaquePointer?
        guard sqlite3_prepare_v2(database, "SELECT rowid, \(names) FROM \(quoted(target)) ORDER BY rowid", -1, &reading, nil) == SQLITE_OK,
              let reading else { return failure(SQLITE_ERROR) }
        defer { sqlite3_finalize(reading) }
        var seen = [Bool](repeating: false, count: count)
        var cells: [(record: Int, column: Int, value: String)] = []
        var inserted: [[String]] = []
        func text(_ position: Int32) -> String {
            switch sqlite3_column_type(reading, position) {
            case SQLITE_NULL: return ""
            case SQLITE_INTEGER: return String(sqlite3_column_int64(reading, position))
            case SQLITE_FLOAT:
                let text = String(format: "%.15g", sqlite3_column_double(reading, position))
                return entry.table.decimalComma ? text.replacingOccurrences(of: ".", with: ",") : text
            default: return sqlite3_column_text(reading, position).map { String(cString: $0) } ?? ""
            }
        }
        while sqlite3_step(reading) == SQLITE_ROW {
            let index = Int(sqlite3_column_int64(reading, 0)) - 1
            guard index >= 0 else { continue }
            if index >= count {
                inserted.append((0..<columns.count).map { text(Int32($0 + 1)) })
                continue
            }
            seen[index] = true
            let row = source.rows[offset + index]
            for column in 0..<columns.count {
                let original = column < row.count ? row[column] : ""
                let position = Int32(column + 1)
                switch sqlite3_column_type(reading, position) {
                case SQLITE_NULL:
                    if !original.isEmpty { cells.append((offset + index, column, "")) }
                case SQLITE_INTEGER, SQLITE_FLOAT:
                    let number = sqlite3_column_double(reading, position)
                    // A number that is what it was stays as it was written, "0,04" and not "0.04".
                    if let before = Double(original.replacingOccurrences(of: ",", with: ".")), before == number { continue }
                    cells.append((offset + index, column, text(position)))
                default:
                    let value = text(position)
                    if value != original { cells.append((offset + index, column, value)) }
                }
            }
        }
        let deleted = (0..<count).filter { !seen[$0] }.map { offset + $0 }
        // The statement may do only what its kind says: INSERT adds rows, UPDATE changes cells, DELETE removes rows.
        let fits: Bool
        switch kind {
        case .insert: fits = cells.isEmpty && deleted.isEmpty
        case .update: fits = deleted.isEmpty && inserted.isEmpty
        case .delete: fits = cells.isEmpty && inserted.isEmpty
        }
        guard fits else {
            return .done(.failure(String(localized: "Die Anweisung ändert mehr, als sie darf: INSERT fügt nur Zeilen hinzu, UPDATE ändert nur Zellen, DELETE entfernt nur Zeilen.")))
        }
        let edit = Edit(kind: kind, cells: cells, deleted: deleted, inserted: inserted, matched: matched,
                        revision: source.revision, seconds: Date.now.timeIntervalSince(start))
        return .done(.edit(edit))
    }

    private func read(_ statement: OpaquePointer, since start: Date) -> Attempt {
        let count = Int(sqlite3_column_count(statement))
        guard count > 0 else { return .done(.failure(String(localized: "Das ist keine Abfrage."))) }
        let header = (0..<count).map { String(cString: sqlite3_column_name(statement, Int32($0))) }
        let comma = loaded.values.contains { $0.table.decimalComma }
        var rows: [[String]] = []
        while true {
            let code = sqlite3_step(statement)
            if code == SQLITE_DONE { break }
            guard code == SQLITE_ROW else {
                if code == SQLITE_INTERRUPT { return .done(.failure(String(localized: "Die Abfrage wurde abgebrochen."))) }
                return failure(code)
            }
            rows.append((0..<count).map { column in
                let index = Int32(column)
                switch sqlite3_column_type(statement, index) {
                case SQLITE_NULL:
                    return ""
                case SQLITE_INTEGER:
                    return String(sqlite3_column_int64(statement, index))
                case SQLITE_FLOAT:
                    let text = String(format: "%.15g", sqlite3_column_double(statement, index))
                    return comma ? text.replacingOccurrences(of: ".", with: ",") : text
                default:
                    return sqlite3_column_text(statement, index).map { String(cString: $0) } ?? ""
                }
            })
        }
        return .done(.table(header: header, rows: rows, seconds: Date.now.timeIntervalSince(start)))
    }
}

/// SQLite reports in English only; the usual messages are put into the language of the app. The original
/// is kept for the tooltip, so that it can still be looked up.
enum SQLErrors {
    static func localized(_ message: String) -> (text: String, original: String?) {
        guard let text = translate(message) else { return (message, nil) }
        return (text, message)
    }

    private static func after(_ prefix: String, in message: String) -> String? {
        message.hasPrefix(prefix) ? String(message.dropFirst(prefix.count)) : nil
    }

    private static func translate(_ message: String) -> String? {
        if let name = after("no such column: ", in: message) { return String(localized: "Es gibt keine Spalte „\(name)“.") }
        if let name = after("no such function: ", in: message) { return String(localized: "Es gibt keine Funktion „\(name)“.") }
        if let name = after("ambiguous column name: ", in: message) {
            return String(localized: "Die Spalte „\(name)“ ist mehrdeutig; setze den Tabellennamen davor (Tabelle.Spalte).")
        }
        if let name = after("unrecognized token: ", in: message) {
            let token = name.trimmingCharacters(in: CharacterSet(charactersIn: "\""))
            return String(localized: "Unbekanntes Zeichen „\(token)“.")
        }
        if message.hasPrefix("near \""), let end = message.range(of: "\": syntax error") {
            let near = String(message[message.index(message.startIndex, offsetBy: 6)..<end.lowerBound])
            return String(localized: "Syntaxfehler nahe „\(near)“.")
        }
        if message == "incomplete input" { return String(localized: "Die Abfrage ist nicht vollständig.") }
        if let rest = after("misuse of aggregate function ", in: message) ?? after("misuse of aggregate: ", in: message) {
            let function = rest.trimmingCharacters(in: CharacterSet(charactersIn: "."))
            return String(localized: "Die Aggregatfunktion \(function) ist hier nicht erlaubt.")
        }
        if let rest = after("wrong number of arguments to function ", in: message) {
            let function = rest.trimmingCharacters(in: CharacterSet(charactersIn: "."))
            return String(localized: "Falsche Anzahl von Argumenten für \(function).")
        }
        return nil
    }
}

enum SQLResults {
    /// Whether a result that was not changed since it opened closes without the question to save it.
    /// On unless it was switched off; the question comes as soon as the result was edited.
    static var closesWithoutAsking: Bool {
        get { UserDefaults.standard.object(forKey: key) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: key) }
    }

    private static let key = "CloseUnchangedResults"
}
