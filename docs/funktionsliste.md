# Funktionsliste

Stefan hat den Funktionsumfang von Modern CSV als Vorlage gegeben (14.12.2026). Wir gehen die Punkte der Reihe nach durch: passt es zu Semikolon, und wie setzen wir es um? Gebaut wird ein Punkt erst, wenn er besprochen ist.

Stand je Punkt: offen · entschieden · gebaut · verworfen

## 1. Bearbeiten — gebaut (Builds 11–14)

Schon vorhanden: Zellen bearbeiten; einen zusammenhängenden Bereich, ganze Zeilen oder Spalten wählen; Inhalt leeren; Zeilen und Spalten einfügen und löschen; Widerrufen.

- [x] Kopieren, Ausschneiden, Einsetzen: ein einzelner Wert füllt die Auswahl
- [x] Mehrfachauswahl (nicht zusammenhängend, ⌘-Klick): nur ganze Zeilen und Spalten
- [x] Zeilen und Spalten verschieben: Menü und ⌃⌘-Pfeile
- [x] Zellen, Zeilen und Spalten ziehen und ablegen: nur ganze Zeilen und Spalten, keine Zellblöcke
- [x] Zeilen und Spalten duplizieren: ⌘D
- [x] Zellen und Spalten teilen und verbinden: nur Spalten
- [x] Kontextmenü an Zeilen- und Spaltenköpfen (Build 15)
- [x] Trennzeichen beim Kopieren in den Einstellungen: Tabulator, Semikolon, Komma, wie im Dokument (Build 15)

## 2. Suchen, Sortieren, Filtern — gebaut (Builds 17–20)

- [x] Suchen mit Hervorhebung beim Tippen, reguläre Ausdrücke
- [x] Ersetzen mit Vorschau
- [x] Sortieren (Doppelklick auf die Spalte): die Daten werden wirklich umsortiert
- [x] Filtern: alle oder eine Bedingung; Text, Zahl, Datum, leer, mehrfach, RegEx, Wertlisten (Build 22). Noch offen: verschachtelte Gruppen
- [x] Zeilen und Spalten ausblenden: nur Spalten; Zeilen über den Filter
- [x] Ergebnis von Filter oder Sortierung als eigene Datei sichern: Ablage → Sichtbares exportieren

## 3. Große Dateien — erster Schritt gebaut (Build 24)

- [x] Mehr als eine Million Zeilen; Filtern und Suchen auf allen Kernen
- [x] Sparsames Widerrufen bei Spaltenänderungen
- [x] Fortschritt beim Öffnen und Sortieren; Sichern hält das Fenster nicht auf
- [ ] Wenig Speicher (zurückgestellt: derzeit rund das Fünffache der Dateigröße)

## 4. Oberfläche — gebaut (Builds 29–32)

- [x] Eingabevorschläge aus den Werten der Spalte (abschaltbar)
- [x] Spaltenwerkzeuge: sortieren, Kurzinfos, Werteliste zum Filtern
- [x] Spalten und Zeilen fixieren (Kopfzeile: schon vorhanden)
- [x] Ansicht je Datei merken (statt „Verhalten je Dateiendung“): Spaltenbreiten, ausgeblendete und
      fixierte Spalten und Zeilen, Stil, Spaltentitel. Trennzeichen und Kodierung seit Block 7.
- Weggelassen: Befehlssuche (Menü „Hilfe“), eigene Tastenkürzel (Systemeinstellungen), Farbschemata
  (hell und dunkel folgen dem System)

## 5. Auswertung — gebaut (Builds 69–73)

- [x] Statistik je Spalte: Median, Quartile, Standardabweichung, Varianz (Stichprobe, n − 1), häufigster Wert in den Spaltenwerkzeugen (Build 69)
- [x] Spaltenanalyse: Tabelle → Spalten analysieren, eine Zeile je Spalte als neue Tabelle (Build 70); Summe, Mittelwert und Median der Auswahl in der Statusleiste (Build 70)
- [x] Eindeutige Werte mit Häufigkeit: Werteliste in den Spaltenwerkzeugen (Builds 29–32); mit SQL auch `GROUP BY` und `count()` (Build 49)
- [x] Pivot-Tabellen: Tabelle → Pivot-Tabelle …, bis zu zwei Zeilenspalten, optional Spalten, sechs Rechenarten, Summen, Ergebnis als neue Tabelle (Build 72)
- [x] Diagramme: Tabelle → Diagramm … als Tab (Swift Charts), Säulen, Balken, Linie, Fläche, Kreis, Streuung; Schnappschuss mit Aktualisieren; PNG/PDF und Kopieren (Build 73)

## 6. Erweiterungen — teilweise (Skripte gebaut, Formeln offen)

- [ ] Formeln (bei Modern CSV in Python)
- [x] Skripte und externe Programme: eigene Skripte in jeder Sprache, siehe „Externe Skripte“ unten (Builds 65–67). Makros ohne Skript (Aufzeichnen) sind nicht geplant

## 7. Dateien und Formate — gebaut (Builds 33–39)

- [x] Trennzeichen, Kodierung, Zeilenende: erkannt und wählbar („Neu einlesen mit“, „Sichern mit“,
      Statuszeile); die Lesart wird je Datei gemerkt
- [x] Fehlerhafte Dateien: Hinweisbalken mit „Zeigen“
- [x] Bei Änderungen von außen neu laden
- [x] Dateien ins Fenster ziehen (keine Ordner)
- [x] Dateien teilen (nach Zeilenzahl oder Spaltenwerten, Kopfzeile in jeder Datei) und anhängen
      (Zuordnung nach Kopfzeilen)
- [x] Duplizieren und Umbenennen
- [x] Drucken und als PDF sichern
- [x] Markdown- und HTML-Tabellen kopieren und einsetzen
- Weggelassen: eigener strenger RFC-4180-Modus (der Hinweisbalken nennt Verstöße), Löschen (Finder)

## 8. Datenwerkzeuge — teilweise (über Skripte, SQL und eigene Befehle)

- [ ] Mehrzeilige Zellen (zurückgestellt: für CSV ein ungewöhnlicher Fall, Entscheidung 19.12.2026)
- [ ] Spalten vergleichen und abgleichen (ein JOIN in der SQL-Seitenleiste deckt vieles ab)
- [ ] Spalten nachschlagen (geht schon per SQL-JOIN über zwei Dateien)
- [x] Datums- und Zeitformate umwandeln: Tabelle → Datumsformat umwandeln …, mit Vorschau, Lesereihenfolge, Zielformaten und eigenem Muster (Build 71)
- [x] Transponieren: Beispielskript „Transponieren“ (Build 65), kein eigener Menübefehl
- [x] Groß- und Kleinschreibung ändern: Beispielskript „Spalte in Großbuchstaben“ (Build 65), in SQL `upper()` und `lower()`; kein eigener Menübefehl

## SQL-Abfragen (Build 49, Phase 1: lesen)

- [x] SQLite im Speicher; nur SELECT (Sperre über den Authorizer), Aggregate, GROUP BY, ORDER BY, JOIN
- [x] Rechte Seitenleiste (⌥⌘S): Tabellen und Spalten, Abfragefeld, ⌘↩; Ergebnis als neues ungesichertes Dokument
- [x] Namen: aktuelle Tabelle `data`, andere Dateien nach Dateiname oder Alias, Spalten bereinigt, `column1` ab 1
- [x] Spaltentypen nur bei sauberen Zahlen (Dezimalkomma erkannt), führende Nullen bleiben Text
- [x] Syntaxfarben (Build 50): Schlüsselwörter, Funktionen, bekannte Namen, Zeichenketten, Zahlen, Kommentare; Trenner zwischen Liste und Abfrage ziehbar, Rollbalken wie in der Tabelle
- [x] Phase 2a: UPDATE und DELETE auf die Tabelle des Fensters, Undo in einem Schritt, Änderungsanzeige, Rückfrage ab 1000 Zeilen (Build 57)
- [x] Phase 2b: INSERT (neue Zeilen am Ende der Tabelle, Undo in einem Schritt, Build 58)
- [x] Vervollständigung (Namen, Funktionen, Schlüsselwörter; Build 52), SQL-Symbol in der Statusleiste
- [x] Eigene Tabelle unter ihrem Dateinamen und als data, Einfügen mit Leerzeichen oder Komma (Build 53)
- [x] Symbole Leeren/Einfügen, fester Meldungsplatz, übersetzte SQLite-Fehler, kein database nach data (Build 54)
- [x] Einstellung: unveränderte Abfrageergebnisse ohne Rückfrage schließen (Build 55)
- [x] Englisches Original der Fehlermeldung nur im Tooltip (Build 56)
- [x] Phase 3: Verlauf (50 Abfragen), deutsche Sortierung (GERMAN als Standard für Textspalten, NATSORT) (Build 59)

## Externe Skripte (Builds 65–67)

Nach dem Vorbild von Bleistift: Skripte im Ordner `~/Library/Application Scripts/<Bundle-ID>/`, Menü „Skripte“, Ausführung über `NSUserUnixTask`.

- [x] Eingabe `selection`, `columns`, `table`, `none`; Ausgabe `replace-selection`, `replace-table`, `new-table`, `copy`, `none`; Format `csv` (Standard, mit dem Trennzeichen der Datei) und `tsv`
- [x] Ein Undo-Schritt „Skript: Name“, geänderte Zellen markiert, Fehleranzeige, Schutz bei Änderung während des Laufs
- [x] Argumente: Pfad, Zeile, Spalte, Kopfzeile (1/0), Trennzeichen (NSUserUnixTask kennt keine Umgebungsvariablen)
- [x] Drei Beispielskripte (Großbuchstaben, Transponieren, doppelte Zeilen entfernen)
- [x] Schritt 2 (Build 66): Eingaben `visible` und `rows`, Ausgaben `append-rows` und `insert-column`, Abbrechen langer Läufe
- [x] Schritt 3 (Build 67): `@format json`
- Entschieden: kein Tastaturkürzel je Skript, keine Befehlspalette

## Fenster

- [x] Größe, Position und Vollbild des Fensters merken, unabhängig von der Datei (Build 61)
- [x] Pos1 und Ende zu Anfang und Ende der Zeile, mit ⌘ zu Anfang und Ende der Spalte (Build 62)

## Änderungen sichtbar machen (Build 48)

- [x] Geänderte Zellen orange mit Ecke, neue Zeilen und Spalten blau (grün wäre die Auswahlfarbe); Bezugspunkt ist die Datei beim Öffnen oder letzten Sichern
- [x] Untertitel im Fenstertitel: „Bearbeitet · 3 Zellen geändert, 1 Zeile neu …“ (macOS zeigt „– Bearbeitet“ nur bei automatischem Sichern)
- [x] Kontextmenü: „Original wiederherstellen“, „Alle Änderungen dieser Zeile verwerfen“; Bearbeiten: Nächste/Vorherige Änderung (⌥⌘G), Alle Änderungen verwerfen
- [x] „Änderungen hervorheben“ im Menü Darstellung und in den Einstellungen

## Vor den ersten Tests (Build 47)

- [x] Unveränderte Zeilen werden so gesichert, wie sie gelesen wurden; geprüft mit `./scripts/test.sh`
- [x] Excels Zeile `sep=;` wird erkannt und behalten

## Aus den Einstellungen von Modern CSV — gebaut (Build 46)

- [x] Schriftgröße: ⌘+, ⌘−, ⌘0 und Einstellung, für alle Fenster
- [x] Zeilen abwechselnd schattieren (anfangs aus)
- [x] Im Texteditor öffnen: Menü „Ablage“, in der App für reinen Text
- [x] Zeile und Spalte der aktuellen Zelle hervorheben: zwei getrennte Einstellungen unter „Darstellung“, anfangs aus (Build 75, getrennt Build 77)
- [x] „Nur lesen“: Ablage → Nur lesen, je Datei gemerkt, Schloss in der Statusleiste und „– Nur lesen“ im Titel; sperrt Bearbeiten, Einfügen, Löschen, Verschieben, Sortieren, SQL-Änderungen und ändernde Skripte (Build 76)
- Weggelassen: überzählige Zeilen entfernen und abschließende Trennzeichen (schreibt die Datei um),
  nach jeder Änderung sichern, Suchmaschine und Online-Karte, Theme, Tastenkürzel, Tab-Leiste,
  Updates, Puffer, Mindestzahlen, Einrasten, UUID-Typ, „Default“ je Zeile
