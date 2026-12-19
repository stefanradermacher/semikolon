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

// Semikolon promises to leave files as they are. These checks read difficult files the way the app
// does, write them again and compare byte for byte, also after a change. Run with scripts/test.sh.

import AppKit

var checks = 0
var failures = 0

@MainActor
func check(_ ok: Bool, _ name: String, _ detail: @autoclosure () -> String = "") {
    checks += 1
    guard !ok else { return }
    failures += 1
    print("FEHLER  \(name)  \(detail())")
}

let csv = "public.comma-separated-values-text"

@MainActor
func open(_ data: Data, type: String = csv) -> CSVDocument {
    let document = CSVDocument()
    document.undoManager?.groupsByEvent = false
    try! document.read(from: data, ofType: type)
    return document
}

@MainActor
func written(_ document: CSVDocument) -> Data { try! document.data(ofType: csv) }

@MainActor
func change(_ document: CSVDocument, _ body: () -> Void) {
    document.undoManager?.beginUndoGrouping()
    body()
    document.undoManager?.endUndoGrouping()
}

func shown(_ data: Data) -> String {
    String(data: data, encoding: .utf8).map { $0.debugDescription } ?? data.map { String(format: "%02x", $0) }.joined(separator: " ")
}

@MainActor
func same(_ data: Data, _ name: String, type: String = csv) {
    let out = written(open(data, type: type))
    check(out == data, "\(name): unverändert gesichert", "\n        erwartet \(shown(data))\n        bekommen \(shown(out))")
}

@MainActor
func same(_ text: String, _ name: String) { same(Data(text.utf8), name) }

/// Changes one cell and expects exactly the given file.
@MainActor
func edited(_ text: String, row: Int, column: Int, to value: String, gives expected: String, _ name: String) {
    let document = open(Data(text.utf8))
    change(document) { document.setCell(row: row, column: column, to: value) }
    let out = written(document)
    check(out == Data(expected.utf8), "\(name): nach einer Änderung", "\n        erwartet \(expected.debugDescription)\n        bekommen \(shown(out))")
}

@MainActor
func checkFiles() {
// MARK: Unchanged files

same("a,b,c\n1,2,3\n", "Komma")
same("a;b;c\n1;2;3\n", "Semikolon")
same("a\tb\n1\t2\n", "Tabulator")
same("a|b\n1|2\n", "senkrechter Strich")
same("a,b\r\n1,2\r\n", "CRLF")
same("a,b\r1,2\r", "CR")
same("a,b\n1,2", "ohne Zeilenende am Schluss")
same("a,b\r\n1,2\n3,4\r\n", "gemischte Zeilenenden")
same("\u{FEFF}a,b\n1,2\n", "UTF-8 mit BOM")
same("\"a\",\"b\"\n\"1\",\"2\"\n", "alles in Anführungszeichen")
same("a,b\n\"1\",2\n3,\"4\"\n", "einzelne unnötige Anführungszeichen")
same("\"a\",\"b\"\n1,\"x\"\n2,\"y\"\n", "nur Textspalte in Anführungszeichen")
same("a,b\n\"1,5\",\"sagt \"\"ja\"\"\"\n", "Trennzeichen und Anführungszeichen in der Zelle")
same("a,b\n\"erste\nzweite\",2\n", "mehrzeilige Zelle")
same("a,b\r\n\"erste\r\nzweite\",2\r\n", "mehrzeilige Zelle mit CRLF")
same("a,b\n5\" Rohr,2\n", "Anführungszeichen mitten im Text")
same("a,b\n\"1\"x,2\n", "Text hinter dem Anführungszeichen")
same("a,b\n1,\"offen\n", "offenes Anführungszeichen")
same("a,b\n1,2\n\n3,4\n", "Leerzeile in der Mitte")
same("a,b\n1,2\n\n", "Leerzeile am Ende")
same("a,b\n1,2\n\"\"\n", "leeres Feld als Zeile")
same("a,b,\n1,2,\n", "Trennzeichen am Zeilenende")
same("a,b,c\n1\n2,3\n4,5,6,7\n", "ungleich lange Zeilen")
same(" a , b \n 1 , 2 \n", "Leerzeichen")
same("Nr,PLZ\n007,01067\n", "führende Nullen")
same("a,b\n1,\"\"\n", "leeres Feld in Anführungszeichen")
same("", "leere Datei")
same("\n", "nur ein Zeilenende")
same("eine Spalte\nzwei\n", "eine Spalte")
same("sep=;\na;b\n1;2\n", "sep=-Zeile")
same("sep=,\r\na,b\r\n1,2\r\n", "sep=-Zeile mit CRLF")
same("\"sep=;\"\na;b\n", "sep=-Zeile in Anführungszeichen")
same(Data([0xFF, 0xFE]) + "a,b\n1,ü\n".data(using: .utf16LittleEndian)!, "UTF-16 LE")
same(Data([0xFE, 0xFF]) + "a,b\n1,ü\n".data(using: .utf16BigEndian)!, "UTF-16 BE")
same("a;b\nMüller;5 €\n".data(using: .windowsCP1252)!, "Windows-1252")

// MARK: After a change

edited("a,b\n1,2\n3,4\n", row: 1, column: 0, to: "9", gives: "a,b\n9,2\n3,4\n", "einfach")
edited("a,b\n\"1\",2\n3,\"4\"\n", row: 1, column: 1, to: "9", gives: "a,b\n1,9\n3,\"4\"\n", "andere Zeilen bleiben")
edited("\"a\",\"b\"\n\"1\",\"2\"\n\"3\",\"4\"\n", row: 1, column: 0, to: "9",
       gives: "\"a\",\"b\"\n\"9\",\"2\"\n\"3\",\"4\"\n", "alles in Anführungszeichen")
edited("\"a\",\"b\"\n1,\"x\"\n2,\"y\"\n", row: 1, column: 0, to: "9",
       gives: "\"a\",\"b\"\n9,\"x\"\n2,\"y\"\n", "Textspalte in Anführungszeichen")
edited("a,b\r\n1,2\n3,4\r\n", row: 2, column: 0, to: "9", gives: "a,b\r\n1,2\n9,4\r\n", "gemischte Zeilenenden")
edited("a,b\n1,2\n\n3,4\n", row: 1, column: 0, to: "9", gives: "a,b\n9,2\n\n3,4\n", "Leerzeile bleibt")
edited("a,b\n1,2", row: 1, column: 0, to: "9", gives: "a,b\n9,2", "ohne Zeilenende am Schluss")
edited("sep=;\na;b\n1;2\n", row: 1, column: 0, to: "9", gives: "sep=;\na;b\n9;2\n", "sep=-Zeile")
edited("a,b\n1,2\n", row: 1, column: 0, to: "x,y", gives: "a,b\n\"x,y\",2\n", "Trennzeichen eingegeben")

// Rows that read alike but were written differently keep their own spelling.
same("a,b\n1,2\n\"1\",2\n1,2\n", "gleiche Zeilen, verschieden geschrieben")
edited("a,b\n1,2\n3,4\n", row: 3, column: 0, to: "5", gives: "a,b\n1,2\n3,4\n5,\n", "neue Zeile")

// MARK: The sep= line

do {
    let document = open(Data("sep=;\na;b\n1,5;2\n".utf8))
    check(document.rows == [["a", "b"], ["1,5", "2"]], "sep=-Zeile ist keine Tabellenzeile", "\(document.rows)")
    check(document.delimiter == CSV.semicolon, "sep= legt das Trennzeichen fest")
    change(document) { document.setSaveFormat(delimiter: CSV.tab) }
    let out = written(document)
    check(out == Data("sep=\t\na\tb\n1,5\t2\n".utf8), "sep=-Zeile folgt dem neuen Trennzeichen", shown(out))
}

// MARK: Rows that move, and another format

do {
    let document = open(Data("a,b\n\"2\",x\n1,y".utf8))
    change(document) { document.sort(by: 0, ascending: true) }
    let out = written(document)
    check(out == Data("a,b\n1,y\n\"2\",x".utf8), "Sortieren behält die Schreibweise der Zeilen", shown(out))
}
do {
    let document = open(Data("a,b\r\n\"1\",2\r\n".utf8))
    change(document) { document.setSaveFormat(delimiter: CSV.semicolon, lineEnding: "\n") }
    let out = written(document)
    check(out == Data("a;b\n\"1\";2\n".utf8), "anderes Trennzeichen schreibt neu, Anführungszeichen bleiben", shown(out))
}
do {
    let document = open(Data("a,b\n\"1\",2\n".utf8))
    change(document) { document.setCell(row: 1, column: 0, to: "9") }
    document.undoManager?.undo()
    let out = written(document)
    check(out == Data("a,b\n\"1\",2\n".utf8), "Widerrufen stellt auch die Schreibweise her", shown(out))
}

}

@MainActor
func checkChanges() {
    func kind(_ d: CSVDocument, _ r: Int, _ c: Int) -> Changes.Kind? { d.change(row: r, column: c) }
    let text = "n,v\nb,2\na,1\nc,3\n"
    let d = open(Data(text.utf8))
    check(d.changes.summary(of: d.rows).isEmpty, "Geöffnet: nichts geändert")
    change(d) { d.setCell(row: 1, column: 1, to: "9") }
    check(kind(d, 1, 1) == .edited(original: "2"), "Geänderte Zelle erkannt")
    check(d.changes.summary(of: d.rows).edited == 1, "Eine Zelle geändert")
    change(d) { d.setCell(row: 1, column: 1, to: "2") }
    check(d.changes.summary(of: d.rows).isEmpty, "Zurückgeschrieben: keine Änderung mehr")
    change(d) { d.sort(by: 0, ascending: true) }
    check(d.changes.summary(of: d.rows).isEmpty, "Sortieren ist keine Änderung")
    change(d) { d.setCell(row: 1, column: 1, to: "x") }
    change(d) { d.sort(by: 0, ascending: false) }
    check(d.changes.summary(of: d.rows).edited == 1, "Geänderte Zelle bleibt nach dem Sortieren eine")
    let sorted = d.rows.firstIndex { $0[1] == "x" }!
    check(kind(d, sorted, 1) == .edited(original: "1"), "Original wandert mit der Zeile")
    change(d) { d.insertRows(at: 2, count: 2) }
    check(d.changes.summary(of: d.rows).newRows == 2, "Neue Zeilen gezählt")
    change(d) { d.insertColumns(at: 1, count: 1) }
    check(d.changes.summary(of: d.rows).newColumns == 1, "Neue Spalte gezählt")
    d.undoManager?.undo(); d.undoManager?.undo()
    check(d.changes.summary(of: d.rows).newRows == 0, "Einfügen widerrufen")
    change(d) { d.discardAllChanges() }
    check(d.changes.summary(of: d.rows).isEmpty, "Alles verwerfen")
    check(written(d) == Data(text.utf8), "Alles verwerfen stellt die Datei her", shown(written(d)))
    let e = open(Data(text.utf8))
    change(e) { e.deleteRows([1]) }
    check(e.changes.summary(of: e.rows).deletedRows == 1, "Gelöschte Zeile gezählt")
    e.undoManager?.undo()
    check(e.changes.summary(of: e.rows).isEmpty, "Löschen widerrufen: nichts geändert")
    change(e) { e.deleteColumns([0]) }
    check(e.changes.summary(of: e.rows).deletedColumns == 1, "Gelöschte Spalte gezählt")
    e.undoManager?.undo()
    check(e.changes.summary(of: e.rows).isEmpty, "Spalte löschen widerrufen")
    change(e) { e.setCell(row: 2, column: 0, to: "zz") }
    change(e) { e.restoreOriginals(records: [2], columns: [0]) }
    check(e.changes.summary(of: e.rows).isEmpty, "Original wiederhergestellt")
}

@MainActor
func checkSQL() {
    func source(_ name: String, _ text: String, header: Bool = true) -> SQLSession.Source {
        let d = open(Data(text.utf8))
        return SQLSession.Source(id: ObjectIdentifier(d), name: name, file: name + ".csv", rows: d.rows, columnCount: d.columnCount,
                                 hasHeader: header, revision: 1)
    }
    func rows(_ outcome: SQLSession.Outcome) -> [[String]]? {
        if case .table(_, let rows, _) = outcome { return rows }
        return nil
    }
    func header(_ outcome: SQLSession.Outcome) -> [String]? {
        if case .table(let header, _, _) = outcome { return header }
        return nil
    }
    func failed(_ outcome: SQLSession.Outcome) -> Bool {
        if case .failure = outcome { return true }
        return false
    }
    check(SQLNames.identifier("Artikel Nr") == "Artikel_Nr", "Name: Leerzeichen wird Unterstrich")
    check(SQLNames.identifier("  Preis (EUR) ") == "Preis_EUR", "Name: Sonderzeichen zusammengefasst")
    check(SQLNames.identifier("1. Spalte") == "_1_Spalte", "Name: Ziffer am Anfang")
    check(SQLNames.identifier("select") == "select_", "Name: Schlüsselwort")
    check(SQLNames.identifier("Größe") == "Größe", "Name: Umlaute bleiben")
    check(SQLNames.identifier("!!!") == "", "Name: nichts übrig")
    check(SQLNames.unique(["a", "A", "b", "a"]) == ["a", "A_2", "b", "a_3"], "Namen: doppelte nummeriert", "\(SQLNames.unique(["a", "A", "b", "a"]))")
    check(SQLNames.columns(header: ["x", "", "x"], count: 4).map(\.name) == ["x", "column2", "x_2", "column4"], "Spalten ohne Namen")

    let orders = source("data", "Kunde;Stadt;Menge;Preis;PLZ\nMeier;Köln;200;0,04;01067\nSchulz;Köln;100;0,03;50667\nWeber;Bonn;150;0,07;53111\nKrämer;Köln;;1,95;50668\n")
    let session = SQLSession()
    var out = session.runAndWait("SELECT count(*), min(Menge), max(Menge), sum(Menge) FROM data", sources: [orders])
    check(rows(out) == [["4", "100", "200", "450"]], "Aggregate", "\(out)")
    out = session.runAndWait("select Stadt, count(*) as n, sum(Preis) from data group by Stadt order by n desc, Stadt", sources: [orders])
    check(rows(out) == [["Köln", "3", "2,02"], ["Bonn", "1", "0,07"]], "GROUP BY und ORDER BY mit Dezimalkomma", "\(out)")
    check(header(out) == ["Stadt", "n", "sum(Preis)"], "Spaltennamen des Ergebnisses")
    out = session.runAndWait("SELECT PLZ FROM data WHERE PLZ LIKE '0%'", sources: [orders])
    check(rows(out) == [["01067"]], "Postleitzahl mit Null bleibt Text", "\(out)")
    out = session.runAndWait("SELECT rowid, Kunde FROM data WHERE Menge > 120 ORDER BY rowid", sources: [orders])
    check(rows(out) == [["1", "Meier"], ["3", "Weber"]], "rowid ist die Zeilennummer, Zahlenvergleich", "\(out)")
    out = session.runAndWait("SELECT avg(Menge) FROM data", sources: [orders])
    check(rows(out) == [["150"]], "Leere Zahl ist NULL", "\(out)")
    out = session.runAndWait("SELECT * FROM data;  ", sources: [orders])
    check(rows(out)?.count == 4, "Abschließendes Semikolon")
    out = session.runAndWait("SELECT 1; SELECT 2", sources: [orders])
    check(failed(out), "Nur eine Anweisung")
    for bad in ["UPDATE data SET Menge = 1", "DELETE FROM data", "DROP TABLE data", "CREATE TABLE x (a)", "PRAGMA table_info(data)",
                "ATTACH DATABASE ':memory:' AS x", "INSERT INTO data VALUES (1,2,3,4,5)"] {
        check(failed(session.runAndWait(bad, sources: [orders])), "Gesperrt: \(bad)")
    }
    check(failed(session.runAndWait("SELECT * FROM gibtesnicht", sources: [orders])), "Unbekannte Tabelle")
    check(failed(session.runAndWait("SELEKT 1", sources: [orders])), "Syntaxfehler")

    let kunden = source("Kunden", "Name,Land\nMeier,DE\nSchulz,AT\n")
    out = session.runAndWait("SELECT d.Kunde, k.Land FROM data d JOIN kunden k ON k.Name = d.Kunde ORDER BY d.Kunde", sources: [orders, kunden])
    check(rows(out) == [["Meier", "DE"], ["Schulz", "AT"]], "Verbund über zwei Dateien", "\(out)")

    let edited = SQLSession.Source(id: orders.id, name: "data", file: "data.csv", rows: orders.rows + [["Neu", "Köln", "1", "1,00", "1"]],
                                   columnCount: 5, hasHeader: true, revision: 2)
    out = session.runAndWait("SELECT count(*) FROM data", sources: [edited, kunden])
    check(rows(out) == [["5"]], "Geänderte Tabelle wird neu geladen", "\(out)")

    // The table of the window by its own name and as `data`.
    var own = source("Bestellungen", "Kunde,Menge\nMeier,2\nSchulz,5\n")
    own.alsoCalled = "data"
    let two = SQLSession()
    out = two.runAndWait("SELECT sum(Menge) FROM Bestellungen", sources: [own])
    check(rows(out) == [["7"]], "Eigener Name", "\(out)")
    out = two.runAndWait("SELECT sum(Menge) FROM data", sources: [own])
    check(rows(out) == [["7"]], "data als zweiter Name", "\(out)")
    out = two.runAndWait("SELECT b.Kunde, d.rowid FROM Bestellungen b JOIN data d ON d.rowid = b.rowid ORDER BY b.Kunde", sources: [own])
    check(rows(out) == [["Meier", "1"], ["Schulz", "2"]], "Beide Namen im Verbund, rowid gleich", "\(out)")
    out = two.runAndWait("SELECT * FROM data", sources: [own])
    check(header(out) == ["Kunde", "Menge"], "data zeigt keine Zusatzspalte", "\(out)")
    var changed = SQLSession.Source(id: own.id, name: "Bestellungen", file: own.file, rows: own.rows + [["Weber", "1"]], columnCount: 2,
                                    hasHeader: true, revision: 2)
    changed.alsoCalled = "data"
    out = two.runAndWait("SELECT count(*) FROM data", sources: [changed])
    check(rows(out) == [["3"]], "Zweiter Name nach Änderung neu", "\(out)")
    out = two.runAndWait("SELECT count(*) FROM Bestellungen", sources: [changed])
    check(rows(out) == [["3"]], "Eigener Name nach Änderung neu", "\(out)")

    // UPDATE and DELETE on the table of the window.
    func edit(_ outcome: SQLSession.Outcome) -> SQLSession.Edit? {
        if case .edit(let edit) = outcome { return edit }
        return nil
    }
    func text(_ outcome: SQLSession.Outcome) -> String {
        if case .failure(let text) = outcome { return text }
        return ""
    }
    let doc = open(Data("Kunde;Menge;Preis\nMeier;2;0,04\nSchulz;5;0,10\nWeber;7;\n".utf8))
    var win = SQLSession.Source(id: ObjectIdentifier(doc), name: "Bestellungen", file: "b.csv", rows: doc.rows, columnCount: doc.columnCount,
                                hasHeader: true, revision: 1, alsoCalled: "data", isWritable: true)
    let writer = SQLSession()
    var e = edit(writer.runAndWait("UPDATE Bestellungen SET Menge = Menge * 2 WHERE Kunde = 'Meier'", sources: [win]))
    check(e?.kind == .update && e?.cells.count == 1 && e?.cells.first?.record == 1 && e?.cells.first?.column == 1 && e?.cells.first?.value == "4",
          "UPDATE: eine Zelle, Zeile samt Kopfzeile gezählt", "\(String(describing: e))")
    e = edit(writer.runAndWait("UPDATE data SET Preis = Preis", sources: [win]))
    check(e != nil && e!.cells.isEmpty && e!.matched == 3, "UPDATE ohne neuen Wert: keine Änderung, Schreibweise bleibt", "\(String(describing: e))")
    e = edit(writer.runAndWait("UPDATE data SET Preis = Preis * 2 WHERE Kunde = 'Meier'", sources: [win]))
    check(e?.cells.map(\.value) == ["0,08"], "UPDATE: Dezimalkomma bleibt", "\(String(describing: e))")
    e = edit(writer.runAndWait("UPDATE data SET Kunde = upper(Kunde)", sources: [win]))
    check(e?.cells.map(\.value) == ["MEIER", "SCHULZ", "WEBER"], "UPDATE: Text über data", "\(String(describing: e))")
    e = edit(writer.runAndWait("UPDATE data SET Preis = NULL WHERE Kunde = 'Schulz'", sources: [win]))
    check(e?.cells.map(\.value) == [""] && e?.cells.first?.record == 2, "UPDATE: NULL wird leer", "\(String(describing: e))")
    e = edit(writer.runAndWait("DELETE FROM Bestellungen WHERE Menge > 3", sources: [win]))
    check(e?.kind == .delete && e?.deleted == [2, 3], "DELETE: Zeilen samt Kopfzeile gezählt", "\(String(describing: e))")
    e = edit(writer.runAndWait("DELETE FROM data", sources: [win]))
    check(e?.deleted == [1, 2, 3], "DELETE ohne WHERE", "\(String(describing: e))")
    var o = writer.runAndWait("SELECT count(*), sum(Menge) FROM data", sources: [win])
    check(rows(o) == [["3", "14"]], "Tabelle in der Datenbank bleibt unverändert", "\(o)")
    o = writer.runAndWait("UPDATE Bestellungen SET rowid = 9", sources: [win])
    check(text(o).contains("rowid"), "rowid nicht änderbar", text(o))
    e = edit(writer.runAndWait("INSERT INTO data VALUES ('Neu', 9, 1.5)", sources: [win]))
    check(e?.kind == .insert && e?.inserted == [["Neu", "9", "1,5"]], "INSERT: eine Zeile", "\(String(describing: e))")
    e = edit(writer.runAndWait("INSERT INTO Bestellungen (Kunde) VALUES ('A'), ('B')", sources: [win]))
    check(e?.inserted == [["A", "", ""], ["B", "", ""]], "INSERT: Spaltenliste, fehlende Werte leer", "\(String(describing: e))")
    e = edit(writer.runAndWait("INSERT INTO data SELECT Kunde || '2', Menge, Preis FROM data WHERE Menge > 3", sources: [win]))
    check(e?.inserted == [["Schulz2", "5", "0,1"], ["Weber2", "7", ""]], "INSERT ... SELECT, Dezimalkomma wie in der Tabelle", "\(String(describing: e))")
    o = writer.runAndWait("INSERT INTO data (rowid, Kunde) VALUES (1, 'X')", sources: [win])
    check(failed(o), "INSERT auf bestehende Zeilennummer scheitert", "\(o)")
    o = writer.runAndWait("INSERT OR REPLACE INTO data (rowid, Kunde) VALUES (1, 'X')", sources: [win])
    check(failed(o), "INSERT OR REPLACE ändert keine bestehende Zeile", "\(o)")
    o = writer.runAndWait("SELECT count(*) FROM data", sources: [win])
    check(rows(o) == [["3"]], "Tabelle nach INSERT in der Datenbank unverändert", "\(o)")
    o = writer.runAndWait("INSERT INTO Kunden VALUES (1)", sources: [{ var x = win; x.isWritable = false; return x }()])
    check(failed(o), "INSERT in fremde Tabelle verboten", "\(o)")
    o = writer.runAndWait("DROP TABLE data", sources: [win])
    check(failed(o), "DROP bleibt verboten", "\(o)")
    var other = win
    other.isWritable = false
    o = writer.runAndWait("DELETE FROM Bestellungen", sources: [other])
    check(text(o).contains("nur die Tabelle dieses Fensters"), "Fremde Tabelle nicht änderbar", text(o))
    win.isWritable = true
    // German order.
    let sorting = open(Data("Name\nZimmer\nähnlich\nApfel\nbirne\nÖl\nzebra\nx10\nx2\n".utf8))
    let sortSource = SQLSession.Source(id: ObjectIdentifier(sorting), name: "Sort", file: "s.csv", rows: sorting.rows, columnCount: 1,
                                       hasHeader: true, revision: 1)
    o = writer.runAndWait("SELECT Name FROM Sort ORDER BY Name", sources: [sortSource])
    check(rows(o)?.map { $0[0] } == ["ähnlich", "Apfel", "birne", "Öl", "x10", "x2", "zebra", "Zimmer"], "ORDER BY deutsch: Umlaute bei ihrem Buchstaben", "\(rows(o))")
    o = writer.runAndWait("SELECT Name FROM Sort WHERE Name LIKE 'x%' ORDER BY Name COLLATE NATSORT", sources: [sortSource])
    check(rows(o)?.map { $0[0] } == ["x2", "x10"], "COLLATE NATSORT: Zahlen im Text der Reihe nach", "\(o)")
    o = writer.runAndWait("SELECT count(*) FROM Sort WHERE Name = 'apfel'", sources: [sortSource])
    check(rows(o) == [["0"]], "Gleichheit bleibt genau", "\(rows(o))")
    // The document does what was found out, and can be told so again.
    if let found = edit(writer.runAndWait("UPDATE data SET Menge = Menge + 1", sources: [win])) {
        change(doc) { doc.write(found.cells, actionName: "SQL: UPDATE") }
        check(doc.rows.map { $0[1] } == ["Menge", "3", "6", "8"], "Dokument nach UPDATE", "\(doc.rows)")
        check(doc.rows[1][2] == "0,04", "Dokument: unveränderte Zelle bleibt", "\(doc.rows)")
    } else {
        check(false, "UPDATE auf dem Dokument")
    }
    if let found = edit(writer.runAndWait("INSERT INTO data VALUES ('Neu', 1, 2)", sources: [SQLSession.Source(id: ObjectIdentifier(doc), name: "Bestellungen", file: "b.csv", rows: doc.rows, columnCount: doc.columnCount, hasHeader: true, revision: 2, alsoCalled: "data", isWritable: true)])) {
        change(doc) { doc.appendRows(found.inserted, actionName: "SQL: INSERT") }
        check(doc.rows.map { $0[0] } == ["Kunde", "Meier", "Schulz", "Weber", "Neu"], "Dokument nach INSERT", "\(doc.rows)")
        doc.undoManager?.undo()
        check(doc.rows.count == 4, "INSERT lässt sich rückgängig machen", "\(doc.rows)")
        doc.undoManager?.redo()
        doc.undoManager?.undo()
    } else {
        check(false, "INSERT auf dem Dokument")
    }
    if let found = edit(writer.runAndWait("DELETE FROM data WHERE Menge > 4", sources: [SQLSession.Source(id: ObjectIdentifier(doc), name: "Bestellungen", file: "b.csv", rows: doc.rows, columnCount: doc.columnCount, hasHeader: true, revision: 2, alsoCalled: "data", isWritable: true)])) {
        change(doc) { doc.deleteRows(IndexSet(found.deleted), actionName: "SQL: DELETE") }
        check(doc.rows.map { $0[0] } == ["Kunde", "Meier"], "Dokument nach DELETE", "\(doc.rows)")
        doc.undoManager?.undo()
        check(doc.rows.count == 4, "DELETE lässt sich rückgängig machen", "\(doc.rows)")
    } else {
        check(false, "DELETE auf dem Dokument")
    }

    let plain = source("data", "1,x\n2,y\n3,y\n")
    out = session.runAndWait("SELECT column2, sum(column1) FROM data GROUP BY column2 ORDER BY column2", sources: [SQLSession.Source(
        id: plain.id, name: "data", file: "d.csv", rows: plain.rows, columnCount: 2, hasHeader: false, revision: 1)])
    check(rows(out) == [["x", "1"], ["y", "5"]], "Ohne Kopfzeile: column1, column2", "\(out)")
    out = SQLSession().runAndWait("SELECT * FROM data", sources: [SQLSession.Source(
        id: plain.id, name: "data", file: "d.csv", rows: plain.rows, columnCount: 2, hasHeader: true, revision: 1)])
    check(header(out) == ["_1", "x"], "Kopfzeile mit Zahl als Name", "\(out)")
}

@MainActor
func checkStatistics() {
    let odd = NumberStatistics([3, 1, 2, 10, 4])!
    check(odd.median == 3 && odd.sum == 20 && odd.mean == 4 && odd.count == 5, "Median, Summe, Mittelwert (ungerade Zahl)")
    check(odd.firstQuartile == 2 && odd.thirdQuartile == 4, "Quartile wie QUARTILE.INC", "\(odd.firstQuartile) \(odd.thirdQuartile)")
    check(abs(odd.variance! - 12.5) < 1e-9 && abs(odd.standardDeviation! - 12.5.squareRoot()) < 1e-9, "Varianz der Stichprobe (n−1)", "\(odd.variance!)")
    let even = NumberStatistics([1, 2, 3, 4])!
    check(even.median == 2.5 && even.firstQuartile == 1.75, "Median bei gerader Zahl", "\(even.median)")
    let weighted = NumberStatistics([(value: 1, count: 3), (value: 10, count: 1)])!
    check(weighted.median == 1 && weighted.count == 4 && weighted.sum == 13, "Gewichtete Werte wie einzeln")
    check(NumberStatistics([5])!.variance == nil && NumberStatistics([Double]()) == nil, "Eine Zahl hat keine Streuung, keine Zahl keine Kennzahlen")
    let summary = ColumnSummary(["1,5", "2,5", "", "2,5", "10"])
    check(summary.statistics?.median == 2.5 && summary.mode?.value == "2,5" && summary.mode?.count == 2, "Spaltenkennzahlen mit Dezimalkomma", "\(String(describing: summary.statistics?.median))")
    check(ColumnSummary(["a", "b", "a"]).statistics == nil && ColumnSummary(["a", "b"]).mode == nil, "Text ohne Zahlenkennzahlen, Modus erst ab zwei")
}

@MainActor
func checkAnalysis() {
    let number = ColumnAnalysis.row(name: "Menge", cells: ["2", "5", "", "5", "11"])
    check(number[1] == "Ganzzahl" && number[2] == "4" && number[3] == "1" && number[4] == "20", "Spaltenanalyse: Ganzzahl, gefüllt, leer", "\(number)")
    check(number[6] == "2" && number[7] == "11" && number[8] == "5,75" || number[8] == "5.75", "Spaltenanalyse: Minimum, Maximum, Mittelwert", "\(number)")
    check(number[9] == "5" && number[10] == "1" && number[11] == "2", "Spaltenanalyse: Median, Längen", "\(number)")
    let zip = ColumnAnalysis.row(name: "PLZ", cells: ["01067", "01069", "04109"])
    check(zip[1] == "Text" && zip[8] == "", "Postleitzahlen bleiben Text", "\(zip)")
    let someZip = ColumnAnalysis.row(name: "PLZ", cells: ["01067", "50667", "50668"])
    check(someZip[1] == "gemischt" && someZip[8] == "", "Gemischte Postleitzahlen: kein Mittelwert", "\(someZip)")
    let mixed = ColumnAnalysis.row(name: "x", cells: ["1", "2", "drei", " 4"])
    check(mixed[1] == "gemischt" && mixed[12].contains("Text"), "Zahlen mit Text gemischt gemeldet", "\(mixed)")
    check(mixed[12].contains("Leerzeichen"), "Leerzeichen am Rand gemeldet", mixed[12])
    check(ColumnAnalysis.row(name: "d", cells: ["2026-12-31", "2026-01-02"])[1] == "Datum", "Datumsspalte erkannt")
    check(ColumnAnalysis.row(name: "d", cells: ["1,5", "2,25"])[1] == "Dezimalzahl", "Dezimalzahl erkannt")
    let empty = ColumnAnalysis.row(name: "e", cells: ["", ""])
    check(empty[1] == "leer" && empty[4] == "100" && empty[10] == "", "Leere Spalte", "\(empty)")
    check(ColumnAnalysis.row(name: "k", cells: ["a", "b", "c"])[12].contains("alle Werte verschieden"), "Schlüsselspalte erkannt")
    let all = ColumnAnalysis.rows(names: ["a", "b"], table: [["h1", "h2"], ["1", "x"], ["2", "y"]], skipping: 1) { _ in }
    check(all.count == 2 && all[0][1] == "Ganzzahl" && all[1][1] == "Text", "Alle Spalten, Kopfzeile übersprungen", "\(all)")
}

@MainActor
func checkDates() {
    func conv(_ text: String, _ order: DateConversion.Order = .automatic, _ preset: DateConversion.Preset = .iso, keepTime: Bool = true) -> String? {
        DateConversion.convert(text, order: order, pattern: preset.pattern, keepTime: keepTime, preset: preset)
    }
    check(conv("31.12.2026") == "2026-12-31", "Deutsch nach ISO", conv("31.12.2026") ?? "nil")
    check(conv("2026-12-31", .automatic, .german) == "31.12.2026", "ISO nach Deutsch")
    check(conv("12/31/2026", .automatic, .german) == "31.12.2026", "Amerikanisch nach Deutsch")
    check(conv("01/02/2026") == "2026-01-02" && conv("01/02/2026", .dayFirst) == "2026-02-01", "Reihenfolge bei Schrägstrich wählbar")
    check(conv("1.2.26") == "2026-02-01" && conv("1.2.70") == "1970-02-01", "Zweistelliges Jahr")
    check(conv("31-12-2026") == "2026-12-31" && conv("2026/12/31") == "2026-12-31", "Bindestrich und Schrägstrich")
    check(conv("29.02.2026") == nil && conv("29.02.2028") == "2028-02-29", "Schaltjahr geprüft")
    check(conv("31.04.2026") == nil && conv("13/13/2026") == nil, "Ungültige Daten bleiben")
    check(conv("31.12.2026 14:05") == "2026-12-31T14:05" && conv("31.12.2026 14:05:09", .automatic, .german) == "31.12.2026 14:05:09", "Uhrzeit bleibt, Sekunden nur wenn da")
    check(conv("31.12.2026 14:05", .automatic, .iso, keepTime: false) == "2026-12-31", "Uhrzeit weglassen")
    check(conv("2026-12-31T14:05:09Z") == nil && conv("2026-12-31 14:05+01:00") == nil, "Zeitzone: unverändert lassen")
    check(conv("abc") == nil && conv("") == nil && conv("1.2") == nil && conv("12.5.20267") == nil, "Kein Datum")
    check(conv("5.1.2026", .automatic, .american) == "01/05/2026" && conv("5.1.2026", .automatic, .british) == "05/01/2026", "Amerikanisch und britisch")
    check(DateConversion.format(.init(year: 2026, month: 3, day: 4), pattern: "d.M.yy", keepTime: false, preset: nil) == "4.3.26", "Eigenes Muster")
}

@MainActor
func checkPivot() {
    let names = ["Ort", "Art", "Menge"]
    let rows = [["Köln", "A", "2"], ["Köln", "B", "3"], ["Bonn", "A", "5"], ["Köln", "A", "4"], ["Bonn", "A", ""], ["Aachen", "B", "x"]]
    func pivot(_ rowsCols: [Int], _ columns: Int?, _ values: Int?, _ function: Pivot.Function, totals: Bool = false) -> [[String]] {
        Pivot.build(records: rows, names: names, setup: .init(rows: rowsCols, columns: columns, values: values, function: function, totals: totals))
    }
    check(pivot([0], nil, nil, .count) == [["Ort", "Anzahl"], ["Aachen", "1"], ["Bonn", "2"], ["Köln", "3"]], "Pivot: Zeilen zählen", "\(pivot([0], nil, nil, .count))")
    check(pivot([0], nil, 2, .sum) == [["Ort", "Summe – Menge"], ["Aachen", ""], ["Bonn", "5"], ["Köln", "9"]], "Pivot: Summe, Text und leer zählen nicht", "\(pivot([0], nil, 2, .sum))")
    check(pivot([0], 1, 2, .sum) == [["Ort", "A", "B"], ["Aachen", "", ""], ["Bonn", "5", ""], ["Köln", "6", "3"]], "Pivot: Spaltenwerte als Spalten", "\(pivot([0], 1, 2, .sum))")
    check(pivot([0], 1, 2, .sum, totals: true) == [["Ort", "A", "B", "Gesamt"], ["Aachen", "", "", ""], ["Bonn", "5", "", "5"], ["Köln", "6", "3", "9"], ["Gesamt", "11", "3", "14"]], "Pivot: Summen", "\(pivot([0], 1, 2, .sum, totals: true))")
    check(pivot([0], nil, 2, .mean)[3] == ["Köln", "3"] && pivot([0], nil, 2, .median)[3] == ["Köln", "3"], "Pivot: Mittelwert und Median")
    check(pivot([0], nil, 2, .maximum)[3] == ["Köln", "4"] && pivot([0], nil, 2, .minimum)[3] == ["Köln", "2"], "Pivot: Minimum und Maximum")
    check(pivot([0, 1], nil, nil, .count).count == 5 && pivot([0, 1], nil, nil, .count)[1] == ["Aachen", "B", "1"], "Pivot: zwei Zeilenspalten")
    check(pivot([0], nil, 2, .sum, totals: true).last == ["Gesamt", "14"], "Pivot: Gesamtzeile ohne Spalten", "\(String(describing: pivot([0], nil, 2, .sum, totals: true).last))")
    check(pivot([1], nil, 2, .count)[1] == ["A", "3"], "Pivot: Anzahl der gefüllten Werte", "\(pivot([1], nil, 2, .count))")
}

@MainActor
func checkReadOnly() {
    let document = open(Data("a;b\n1;2\n3;4\n".utf8))
    document.setReadOnly(true)
    document.setCell(row: 1, column: 0, to: "x")
    document.deleteRows(IndexSet(integer: 1))
    document.insertColumns(at: 0, count: 1)
    document.sort(inOrder: [0, 2, 1])
    document.paste([["z"]], records: [1], columns: [0])
    document.appendRows([["9", "9"]], actionName: "t")
    check(written(document) == Data("a;b\n1;2\n3;4\n".utf8), "Nur lesen: nichts ändert die Tabelle")
    check(!document.isDocumentEdited, "Nur lesen: Tabelle bleibt unverändert")
    document.setReadOnly(false)
    change(document) { document.setCell(row: 1, column: 0, to: "x") }
    check(document.cell(row: 1, column: 0) == "x", "Nur lesen aus: Ändern geht wieder")
}

@MainActor
func checkCharts() {
    let names = ["Ort", "Art", "Menge", "Preis"]
    let rows = [["Köln", "A", "2", "1,5"], ["Köln", "B", "3", "2"], ["Bonn", "A", "5", "4"], ["Köln", "A", "4", "3"], ["Aachen", "B", "1", "0,5"]]
    func chart(_ setup: ChartData.Setup, _ data: [[String]] = rows) -> ChartData.Content { ChartData.build(records: data, names: names, setup: setup) }
    func pairs(_ content: ChartData.Content) -> [String] { content.points.map { "\($0.label)|\($0.series)|\($0.value)" } }
    var setup = ChartData.Setup(kind: .column, label: 0, values: [2], series: nil, function: .sum, top: 0, order: .byLabel)
    check(pairs(chart(setup)) == ["Aachen|Menge|1.0", "Bonn|Menge|5.0", "Köln|Menge|9.0"], "Diagramm: Summe je Beschriftung", "\(pairs(chart(setup)))")
    setup.order = .byValue
    check(chart(setup).points.map(\.label) == ["Köln", "Bonn", "Aachen"], "Diagramm: nach Wert", "\(chart(setup).points.map(\.label))")
    setup.order = .asInTable
    check(chart(setup).points.map(\.label) == ["Köln", "Bonn", "Aachen"] || chart(setup).points.map(\.label) == ["Köln", "Bonn", "Aachen"], "Diagramm: Tabellenreihenfolge")
    setup.order = .byLabel; setup.series = 1
    check(chart(setup).seriesNames == ["A", "B"] && chart(setup).points.count == 4, "Diagramm: Reihen aus einer Spalte", "\(pairs(chart(setup)))")
    setup.series = nil; setup.values = [2, 3]
    check(chart(setup).seriesNames == ["Menge", "Preis"] && chart(setup).points.count == 6, "Diagramm: Reihe je Wertespalte", "\(pairs(chart(setup)))")
    check(chart(setup).points.first(where: { $0.label == "Köln" && $0.series == "Preis" })?.value == 6.5, "Diagramm: Dezimalkomma in Werten")
    setup.values = []
    check(pairs(chart(setup)) == ["Aachen|Anzahl|1.0", "Bonn|Anzahl|1.0", "Köln|Anzahl|3.0"], "Diagramm: Zeilen zählen", "\(pairs(chart(setup)))")
    setup.values = [2]; setup.top = 1
    check(pairs(chart(setup)) == ["Köln|Menge|9.0", "Sonstige|Menge|6.0"], "Diagramm: größte N und Sonstige", "\(pairs(chart(setup)))")
    setup.function = .mean
    check(chart(setup).points.count == 1 && chart(setup).note != nil, "Diagramm: Rest bei Mittelwert nur gemeldet", "\(pairs(chart(setup)))")
    setup.top = 0; setup.kind = .pie; setup.function = .sum
    check(chart(setup).points.count == 3, "Diagramm: Kreis")
    let dated = [["2026-03-01", "1"], ["2026-01-15", "2"], ["2026-02-10", "3"]]
    var line = ChartData.Setup(kind: .line, label: 0, values: [1], series: nil, function: .sum, top: 0, order: .byLabel)
    let timeline = ChartData.build(records: dated, names: ["Tag", "Wert"], setup: line)
    check(timeline.labelIsDate && timeline.points.map(\.label) == ["2026-01-15", "2026-02-10", "2026-03-01"] && timeline.points.allSatisfy { $0.date != nil }, "Diagramm: Zeitachse sortiert nach Datum")
    line.kind = .scatter
    let scatter = ChartData.build(records: [["1", "2"], ["3", "x"], ["4", "8"]], names: ["x", "y"], setup: line)
    check(scatter.points.count == 2 && scatter.points[1].number == 4 && scatter.points[1].value == 8, "Diagramm: Streuung nur Zahlenpaare", "\(scatter.points.count)")
    let none = ChartData.build(records: rows, names: names, setup: .init(kind: .scatter, label: 0, values: [], series: nil, function: .sum, top: 0, order: .byLabel))
    check(none.points.isEmpty && none.note != nil, "Diagramm: Streuung ohne Werte meldet es")
    let many = (0..<300).map { ["k\($0)", "1"] }
    let big = ChartData.build(records: many, names: ["k", "v"], setup: .init(kind: .column, label: 0, values: [1], series: nil, function: .sum, top: 0, order: .byLabel))
    check(big.points.isEmpty && big.note != nil, "Diagramm: zu viele Kategorien", big.note ?? "")
    let topTen = ChartData.build(records: many, names: ["k", "v"], setup: .init(kind: .column, label: 0, values: [1], series: nil, function: .sum, top: 10, order: .byLabel))
    check(topTen.points.count == 11 && topTen.points.last?.label == "Sonstige" && topTen.points.last?.value == 290, "Diagramm: viele Kategorien mit größten 10")
}

@MainActor
func checkScripts() {
    let url = URL(fileURLWithPath: "/tmp/01 Test Skript.sh")
    var script = UserScript(url: url, header: "#!/bin/zsh\n# comment\n# @input columns\n# @output new-table\n# @format tsv\n")
    check(script.input == .columns && script.output == .newTable && script.format == .tsv, "Skriptkopf gelesen")
    check(script.name == "Test Skript", "Skriptname ohne Nummer und Endung", script.name)
    script = UserScript(url: url, header: "#!/bin/zsh\ncat\n")
    check(script.input == .selection && script.effectiveOutput == .replaceSelection && script.format == .csv, "Ohne Angaben: Auswahl, ersetzen, CSV")
    script = UserScript(url: url, header: "// @input table\n")
    check(script.effectiveOutput == .replaceTable, "Ganze Tabelle als Eingabe ersetzt die ganze Tabelle")
    script = UserScript(url: url, header: "-- @input Table  \n-- @output REPLACE-TABLE\n")
    check(script.input == .table && script.output == .replaceTable, "Groß- und Kleinschreibung im Kopf egal")

    let table = open(Data("Name;Ort\nMeier;Köln\n\"Schulz; \"\"Sohn\"\"\";Bonn\n".utf8))
    let csvScript = UserScript(url: url, header: "")
    let delimiter = csvScript.delimiter(of: table)
    check(delimiter == CSV.semicolon, "CSV mit dem Trennzeichen der Datei", "\(delimiter)")
    let text = csvScript.text(of: table.rows, delimiter: delimiter)
    check(text == "Name;Ort\nMeier;Köln\n\"Schulz; \"\"Sohn\"\"\";Bonn\n", "Tabelle als Text für das Skript", text)
    check(csvScript.block(from: text, delimiter: delimiter) == table.rows, "Text und Tabelle hin und zurück")
    check(csvScript.block(from: "a;b\r\nc;d", delimiter: delimiter) == [["a", "b"], ["c", "d"]], "Ausgabe ohne Zeilenende am Schluss")
    check(csvScript.block(from: "\u{FEFF}a;b\n", delimiter: delimiter) == [["a", "b"]], "Bytereihenfolgemarke fällt weg")
    check(csvScript.block(from: "", delimiter: delimiter).isEmpty && csvScript.block(from: "\n\n", delimiter: delimiter).isEmpty, "Leere Ausgabe ist keine Tabelle")
    let tsv = UserScript(url: url, header: "# @format tsv")
    check(tsv.delimiter(of: table) == CSV.tab, "TSV mit Tabulator")

    // The result goes into the document as one step.
    let doc = open(Data("Name;Menge\nA;1\nB;2\nC;3\n".utf8))
    change(doc) { doc.paste([["x"], ["y"]], records: [2, 3], columns: [1], actionName: "Skript: Test") }
    check(doc.rows.map { $0[1] } == ["Menge", "1", "x", "y"], "Ergebnis ab der Zelle eingesetzt", "\(doc.rows)")
    check(doc.undoManager?.undoActionName == "Skript: Test", "Name des Schritts", doc.undoManager?.undoActionName ?? "")
    doc.undoManager?.undo()
    check(doc.rows.map { $0[1] } == ["Menge", "1", "2", "3"], "Einsetzen widerrufbar", "\(doc.rows)")
    change(doc) { doc.replaceTable([["Name", "Menge", "Neu"], ["A", "1", "p"]], actionName: "Skript: Test") }
    check(doc.rows.count == 2 && doc.columnCount == 3, "Ganze Tabelle ersetzt, mit anderer Größe", "\(doc.rows)")
    doc.undoManager?.undo()
    check(doc.rows.count == 4 && doc.columnCount == 2, "Ersetzen der Tabelle widerrufbar", "\(doc.rows)")
    change(doc) { doc.appendRows([["D", "4", "extra"], ["E"]], actionName: "Skript: Test") }
    check(doc.rows.count == 6 && doc.columnCount == 3 && doc.rows[5] == ["E", "", ""], "Zeilen anhängen, Tabelle wird breiter", "\(doc.rows)")
    doc.undoManager?.undo()
    check(doc.rows.count == 4 && doc.columnCount == 2 && doc.rows[1] == ["A", "1"], "Anhängen widerrufbar", "\(doc.rows)")
    let js = UserScript(url: url, header: "# @format json")
    check(js.format == .json, "Format json gelesen")
    check(UserScript.uniqueKeys(["Name", "", "Name"]) == ["Name", "Spalte 2", "Name 2"], "Schlüssel eindeutig", "\(UserScript.uniqueKeys(["Name", "", "Name"]))")
    let jsonRows = [["Meier", "Köln \"A\""], ["Schulz", ""]]
    let jsonString = js.jsonText(of: jsonRows, keys: ["Name", "Ort"])
    check(js.jsonBlock(from: jsonString, known: ["Name", "Ort"], includeHeader: true) == [["Name", "Ort"]] + jsonRows, "JSON mit Objekten hin und zurück", jsonString)
    check(js.jsonBlock(from: jsonString, known: ["Name", "Ort"], includeHeader: false) == jsonRows, "JSON ohne Kopfzeile")
    check(js.jsonBlock(from: js.jsonText(of: jsonRows, keys: nil), known: nil, includeHeader: true) == jsonRows, "JSON ohne Namen: Listen")
    check(js.jsonBlock(from: "[{\"b\": 1, \"a\": true, \"Name\": null, \"c\": 2.5, \"d\": [1]}]", known: ["Name"], includeHeader: true) == [["Name", "a", "b", "c", "d"], ["", "true", "1", "2.5", "[1]"]], "Werte und neue Spalten")
    check(js.jsonBlock(from: "kein json", known: nil, includeHeader: false) == nil, "Ungültiges JSON abgelehnt")
    check(js.jsonBlock(from: " \n", known: nil, includeHeader: false) == [], "Leere Ausgabe")
    let nine = UserScript(url: url, header: "# @input visible\n# @output append-rows\n")
    check(nine.input == .visible && nine.output == .appendRows, "Neue Eingaben und Ausgaben im Kopf")
    check(UserScript(url: url, header: "# @input rows\n# @output insert-column\n").output == .insertColumn, "insert-column gelesen")
}

@MainActor
func checkInsertion() {
    func sep(_ text: String, column: Bool = true) -> String {
        let (b, a) = SQLQueryText.separators(in: text, replacing: NSRange(location: (text as NSString).length, length: 0), isColumn: column)
        return "[\(b)|\(a)]"
    }
    check(sep("") == "[|]", "Leeres Feld: nichts davor", sep(""))
    check(sep("select ") == "[|]", "Nach Leerzeichen nichts", sep("select "))
    check(sep("select") == "[ |]", "Nach Schlüsselwort ein Leerzeichen", sep("select"))
    check(sep("select Kunde") == "[, |]", "Spaltenliste: Komma", sep("select Kunde"))
    check(sep("select count(*)") == "[, |]", "Nach Klammer in der Spaltenliste Komma", sep("select count(*)"))
    check(sep("select Kunde from data order by Stadt") == "[, |]", "ORDER BY: Komma", sep("select Kunde from data order by Stadt"))
    check(sep("select * from data where Stadt") == "[ |]", "WHERE: Leerzeichen", sep("select * from data where Stadt"))
    check(sep("select * from data", column: false) == "[ |]", "Tabelle: Leerzeichen", sep("select * from data", column: false))
    check(sep("select Kunde,") == "[ |]", "Nach Komma ein Leerzeichen", sep("select Kunde,"))
    check(sep("select a.") == "[|]", "Nach Punkt nichts", sep("select a."))
    let (b, a) = SQLQueryText.separators(in: "select  from data", replacing: NSRange(location: 7, length: 0), isColumn: true)
    check(b == "" && a == "", "Zwischen Leerzeichen nichts", "\(b)|\(a)")
    let (b2, a2) = SQLQueryText.separators(in: "selectfrom", replacing: NSRange(location: 6, length: 0), isColumn: true)
    check(b2 == " " && a2 == " ", "Mitten im Text beidseitig", "\(b2)|\(a2)")
}

@MainActor
func checkErrors() {
    let session = SQLSession()
    let d = open(Data("a,b\n1,2\n".utf8))
    let source = SQLSession.Source(id: ObjectIdentifier(d), name: "data", file: "data.csv", rows: d.rows, columnCount: d.columnCount, hasHeader: true, revision: 1)
    func message(_ sql: String) -> String {
        if case .failure(let text) = session.runAndWait(sql, sources: [source]) { return text }
        return ""
    }
    check(message("SELECT x FROM data").hasPrefix("Es gibt keine Spalte „x“."), "Fehler: keine Spalte", message("SELECT x FROM data"))
    check(message("SELECT foo(a) FROM data").hasPrefix("Es gibt keine Funktion „foo“."), "Fehler: keine Funktion", message("SELECT foo(a) FROM data"))
    check(message("SELEC a FROM data").hasPrefix("Syntaxfehler nahe „SELEC“."), "Fehler: Syntax", message("SELEC a FROM data"))
    check(message("SELECT a FROM data WHERE sum(b) > 1").hasPrefix("Die Aggregatfunktion sum() ist hier nicht erlaubt."), "Fehler: Aggregat", message("SELECT a FROM data WHERE sum(b) > 1"))
    check(message("SELECT a FROM data d JOIN data e ON 1 WHERE a = 1").contains("mehrdeutig"), "Fehler: mehrdeutig", message("SELECT a FROM data d JOIN data e ON 1 WHERE a = 1"))
}

@MainActor
func checkCompletion() {
    let cols = ["data": ["Kunde", "Stadt", "Artikel_Nr"], "kunden": ["Name", "Stadt"]]
    func c(_ p: String, _ t: String? = nil) -> [String] { SQLCompletion.candidates(partial: p, afterTable: t, tables: ["data", "Kunden"], columnsOf: cols) }
    check(c("Art") == ["Artikel_Nr"], "Spalte ergänzen", "\(c("Art"))")
    check(c("da").first == "data", "Tabelle zuerst", "\(c("da"))")
    check(c("co").contains("count(") && c("co").contains("coalesce("), "Funktionen mit Klammer", "\(c("co"))")
    check(c("sel") == ["select"], "Schlüsselwort klein", "\(c("sel"))")
    check(c("SEL") == ["SELECT"], "Schlüsselwort groß", "\(c("SEL"))")
    check(c("St", "kunden") == ["Stadt"], "Nach Tabelle. nur deren Spalten", "\(c("St", "kunden"))")
    check(c("zzz").isEmpty, "Nichts passt")
    check(c("data") == [], "Voller Name: kein database", "\(c("data"))")
    check(c("Stadt") == [], "Spaltenname ganz getippt: nichts", "\(c("Stadt"))")
}

@MainActor
func checkHighlighter() {
    let text = "SELECT count(*), 'a''b' -- hi\nFROM data WHERE n > 12.5 AND key = \"Artikel_Nr\""
    let spans = SQLHighlighter.spans(in: text, known: ["data", "n", "key", "artikel_nr"])
    let ns = text as NSString
    func parts(_ kind: SQLHighlighter.Kind) -> [String] { spans.filter { $0.kind == kind }.map { ns.substring(with: $0.range) } }
    check(parts(.keyword) == ["SELECT", "FROM", "WHERE", "AND"], "Schlüsselwörter", "\(parts(.keyword))")
    check(parts(.function) == ["count"], "Funktionen", "\(parts(.function))")
    check(parts(.string) == ["'a''b'"], "Zeichenkette mit doppeltem Hochkomma", "\(parts(.string))")
    check(parts(.comment) == ["-- hi"], "Kommentar", "\(parts(.comment))")
    check(parts(.number) == ["12.5"], "Zahl", "\(parts(.number))")
    check(parts(.name) == ["data", "n", "key", "\"Artikel_Nr\""], "Bekannte Namen vor Schlüsselwörtern", "\(parts(.name))")
    check(SQLHighlighter.spans(in: "/* a\nb */ x", known: []).map(\.kind) == [.comment], "Blockkommentar")
    check(SQLHighlighter.spans(in: "SELECT 'offen", known: []).count == 2, "Offene Zeichenkette bis zum Ende")
}

MainActor.assumeIsolated {
checkFiles()
checkChanges()
checkSQL()
checkCompletion()
checkErrors()
checkInsertion()
checkScripts()
checkStatistics()
checkAnalysis()
checkDates()
checkPivot()
checkCharts()
checkReadOnly()
checkHighlighter()
// A large file with quotes everywhere, to see that it does not take for ever.
do {
    var text = "\"Nr\",\"Text\"\n"
    for number in 0..<200_000 { text += "\"\(number)\",\"Zeile \(number)\"\n" }
    let start = Date.now
    same(text, "große Datei in Anführungszeichen")
    let mixed = text.replacingOccurrences(of: "\"Zeile 1", with: "Zeile 1")
    same(mixed, "große Datei, gemischt geschrieben")
    print(String(format: "Große Dateien: %.1f s", Date.now.timeIntervalSince(start)))
    // Sorting 200,000 lines in German order.
    let big = open(Data(text.utf8))
    let bigSource = SQLSession.Source(id: ObjectIdentifier(big), name: "Gross", file: "g.csv", rows: big.rows, columnCount: 2, hasHeader: true, revision: 1)
    let sorter = SQLSession()
    _ = sorter.runAndWait("SELECT count(*) FROM Gross", sources: [bigSource])
    let sortStart = Date.now
    let sorted = sorter.runAndWait("SELECT Text FROM Gross ORDER BY Text", sources: [bigSource])
    print(String(format: "Sortieren (200.000 Zeilen): %.1f s", Date.now.timeIntervalSince(sortStart)), "\(sorted)".prefix(0))
}

print(failures == 0 ? "Alle \(checks) Prüfungen bestanden." : "\(failures) von \(checks) Prüfungen fehlgeschlagen.")
exit(failures == 0 ? 0 : 1)
}
