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
      fixierte Spalten und Zeilen, Stil, Spaltentitel. Das Trennzeichen erst, wenn man es wählen kann.
- Weggelassen: Befehlssuche (Menü „Hilfe“), eigene Tastenkürzel (Systemeinstellungen), Farbschemata
  (hell und dunkel folgen dem System)

## 5. Auswertung — offen

- [ ] Statistik (Mittelwert, Median, Varianz …)
- [ ] Spaltenanalyse (Datentypen, leere Zellen)
- [ ] Eindeutige Werte mit Häufigkeit
- [ ] Pivot-Tabellen
- [ ] Diagramme

## 6. Erweiterungen — offen

- [ ] Formeln (bei Modern CSV in Python)
- [ ] Skripte und Makros
- [ ] Externe Programme aufrufen

## 7. Dateien und Formate — offen

- [ ] Trennzeichen, Kodierung, Zeilenende erkennen (vorhanden, Wahl von Hand fehlt)
- [ ] Fehlerhaft formatierte Dateien verkraften
- [ ] Bei Änderungen von außen neu laden
- [ ] RFC 4180 (wahlweise streng)
- [ ] Dateien und Ordner hineinziehen
- [ ] Dateien teilen und zusammenführen
- [ ] Datei im Programm duplizieren, umbenennen, löschen
- [ ] Drucken und als PDF sichern
- [ ] Markdown- und HTML-Tabellen kopieren und einsetzen

## 8. Datenwerkzeuge — offen

- [ ] Mehrzeilige Zellen
- [ ] Spalten vergleichen und abgleichen
- [ ] Spalten nachschlagen
- [ ] Datums- und Zeitformate umwandeln
- [ ] Transponieren
- [ ] Groß- und Kleinschreibung ändern
