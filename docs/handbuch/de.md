<!--
Texte des Handbuchs. Daraus erzeugt `swift scripts/make_manual.swift` das PDF
(mit „en“ die englische Fassung).

Oben stehen die Angaben für Titelseite und Dokumentinformationen, danach der Inhalt:
  # Kapitel             beginnt eine neue Seite und einen Eintrag in der Gliederung
  ## Überschrift        Zwischenüberschrift
  Text                  Absatz; Zeilenumbrüche sind egal, eine Leerzeile trennt Absätze
                        (das gilt auch für die Angaben oben)
  - Punkt               Aufzählungspunkt
  > Hinweis             Text im farbigen Kasten
  ![Text](Pfad)         Bildschirmfoto über die ganze Breite, darunter der Text;
                        fehlt die Datei, wird es ausgelassen
  | Befehl | Kürzel |   Zeile der Tastaturkürzel-Tabelle
-->

Dokumenttitel: Semikolon – Handbuch
Thema: CSV-Editor für macOS
Untertitel: Handbuch zum CSV-Editor für macOS
Leitsatz: Deine Daten, wie sie sind.
Einleitung: Tabellen aus Text öffnen, durchsuchen, filtern und bearbeiten, ohne dass die Datei umgedeutet wird.
Kostenlos, werbefrei und ohne Datensammlung.

# Über dieses Handbuch

Semikolon ist ein Editor für CSV-Dateien und verwandte Formate. Eine Tabellenkalkulation deutet beim Öffnen gern um: Führende Nullen verschwinden, aus Nummern werden Datumsangaben, aus langen Ziffernfolgen Potenzzahlen. Semikolon behandelt jede Zelle als den Text, der in der Datei steht.

## Was Semikolon ausmacht

- Ein Gitter, das auch mit über einer Million Zeilen flüssig bleibt
- Suchen und Ersetzen mit Treffern beim Tippen, auch mit regulären Ausdrücken
- Filtern mit mehreren Bedingungen, ohne die Datei zu ändern
- Trennzeichen, Kodierung und Zeilenende werden erkannt und beim Sichern beibehalten
- Teilen, anhängen, drucken und als Markdown oder HTML kopieren
- Kostenlos und quelloffen unter der Apache-Lizenz 2.0, ohne Werbung und ohne Datensammlung
- Deutsch und Englisch

> Semikolon schreibt eine Datei nur, wenn du sie sicherst. Felder bekommen dabei Anführungszeichen, wo sie nötig sind; überflüssige Anführungszeichen aus der Vorlage fallen weg.

# Dateien und Fenster

Dateien öffnest du mit „Ablage → Öffnen …“ (⌘O), per Doppelklick im Finder oder indem du sie auf ein Fenster von Semikolon ziehst. Weitere Dateien erscheinen als Tabs im selben Fenster. Ein neues Dokument legst du mit ⌘N an. Beim Start öffnet Semikolon nur, was du öffnest, nicht die Dateien vom letzten Mal.

## Welche Dateien

Semikolon liest Textdateien, deren Spalten durch Komma, Semikolon, Tabulator oder senkrechten Strich getrennt sind, also `.csv` und `.tsv`. Auch Dateien mit anderen Endungen wie `.txt`, `.tab`, `.psv` oder `.dsv` lassen sich öffnen und werden unter ihrem eigenen Namen gesichert. Excel-Arbeitsmappen liest Semikolon nicht. Beginnt eine Datei mit Excels Zeile `sep=;`, nimmt Semikolon das Trennzeichen daraus; die Zeile erscheint nicht in der Tabelle und bleibt beim Sichern erhalten.

## Standard-App

Damit ein Doppelklick auf eine CSV- oder TSV-Datei Semikolon öffnet, legst du das in den Einstellungen unter „Standard-App“ fest. Semikolon bietet es nach einigen Tagen auch selbst an, höchstens zweimal. „Zurücksetzen“ gibt beide Dateiarten wieder an die Apps zurück, die sie vorher hatten. Unter macOS 15 und frühen Versionen von macOS 26 geht das nur im Finder: eine Datei auswählen, „Ablage → Informationen“, unter „Öffnen mit“ Semikolon wählen und „Alle ändern …“ klicken, für jedes Format einmal. Die Einstellungen nennen dann diesen Weg statt des Knopfs.

## Im Texteditor öffnen

„Ablage → Im Texteditor öffnen“ zeigt die Datei, wie sie wirklich aussieht, in der App, die auf deinem Mac reinen Text öffnet. Bei ungesicherten Änderungen fragt Semikolon vorher, ob es sichern soll.

## Nur lesen

„Ablage → Nur lesen“ sperrt die Tabelle gegen versehentliches Ändern. Dann lassen sich Zellen nicht bearbeiten, Zeilen und Spalten nicht einfügen, löschen, verschieben oder sortieren, und auch Einsetzen, Ersetzen, SQL-Änderungen und Skripte, die die Tabelle ändern würden, sind gesperrt. Ansehen, Suchen, Filtern, Kopieren, Auswertungen und das Sichern in eine neue Datei bleiben möglich. Ein Schloss in der Statusleiste und „– Nur lesen“ im Titel zeigen den Zustand. Semikolon merkt sich die Sperre je Datei; beim nächsten Öffnen ist sie wieder da.

## Sichern und Änderungen von außen

Semikolon schreibt zurück, was es gelesen hat: Zeilen, die du nicht änderst, bleiben Zeichen für Zeichen gleich, mit ihren Anführungszeichen und Zeilenenden, auch wenn du sie verschiebst oder sortierst. In geänderten Zeilen setzt Semikolon Anführungszeichen dort, wo sie nötig sind, und in Spalten, die durchgehend welche hatten.

⌘S sichert, „Sichern unter …“ (⇧⌘S) legt eine neue Datei an, „Duplizieren“ eine Kopie und „Umbenennen …“ gibt der Datei einen anderen Namen. Ändert ein anderes Programm die offene Datei, lädt Semikolon sie neu. Hast du selbst ungesicherte Änderungen, fragt ein Balken, ob du neu laden oder deine Fassung behalten willst.

# Die Tabelle

![Eine Bestellliste in Semikolon](docs/screenshots/1-tabelle.png)

Zeilen und Spalten sind ab 0 nummeriert. Die erste Zeile gilt als Kopfzeile und bleibt beim Scrollen oben stehen; „Tabelle → Erste Zeile als Kopfzeile“ (⇧⌘H) schaltet das ab. Statt Zahlen zeigt „Darstellung → Spaltentitel“ auch Buchstaben wie in Excel.

## Auswählen

- Klick wählt eine Zelle, Ziehen oder ⇧-Klick ein Rechteck
- Ein Klick auf eine Zeilen- oder Spaltennummer wählt die ganze Zeile oder Spalte
- Mit ⌘-Klick auf die Nummern wählst du mehrere einzelne Zeilen oder Spalten
- Die Statusleiste zeigt Größe der Tabelle, Umfang der Auswahl und Länge der Zelle

## Bearbeiten

Wer lostippt, ersetzt den Inhalt der Zelle. ↩ oder ein Doppelklick bearbeitet den vorhandenen Inhalt, ↩ und ⇥ gehen zur nächsten Zelle, Esc verwirft, ⌫ leert die Auswahl. Beim Tippen schlägt Semikolon Werte vor, die in der Spalte schon vorkommen; das lässt sich in den Einstellungen abschalten. Jede Änderung lässt sich mit ⌘Z widerrufen.

Wer außerhalb der Daten in eine leere Zelle schreibt, vergrößert die Tabelle.

## Änderungen erkennen

Was sich gegenüber der Datei geändert hat, erkennst du auf einen Blick: Geänderte Zellen sind orange hinterlegt und haben eine kleine Ecke, neue Zeilen und Spalten sind blau. Unter dem Namen des Fensters steht, wie viele Zellen sich geändert haben und wie viele Zeilen und Spalten neu oder gelöscht sind. Sortieren und Verschieben zählen nicht als Änderung. Nach dem Sichern beginnt der Vergleich von vorn.

Im Kontextmenü einer geänderten Zelle stellt „Original wiederherstellen“ den Inhalt aus der Datei wieder her, „Alle Änderungen dieser Zeile verwerfen“ den der ganzen Zeile. „Bearbeiten → Alle Änderungen verwerfen“ setzt die ganze Tabelle zurück; auch das lässt sich mit ⌘Z widerrufen. Mit ⌥⌘G und ⇧⌥⌘G springst du zur nächsten und vorherigen Änderung. „Darstellung → Änderungen hervorheben“ und die Einstellungen schalten die Farben ab.

## Kopieren und Einsetzen

Kopieren, Ausschneiden und Einsetzen arbeiten auch mit Numbers und Excel zusammen. Ein einzelner eingesetzter Wert füllt die ganze Auswahl. Welches Trennzeichen beim Kopieren verwendet wird, legst du in den Einstellungen fest. „Als Markdown kopieren“ und „Als HTML kopieren“ legen die Auswahl als fertige Tabelle in die Zwischenablage; solche Tabellen lassen sich auch wieder einsetzen.

# Zeilen und Spalten

Die Befehle stehen im Menü „Tabelle“ und im Kontextmenü der Zeilen- und Spaltennummern. Eingefügt werden so viele Zeilen oder Spalten, wie ausgewählt sind. Ausgewählte Zeilen und Spalten lassen sich auch am Kopf an eine andere Stelle ziehen.

## Breite, Fixieren, Ausblenden

Die Breite einer Spalte änderst du an der Trennlinie neben ihrer Nummer; ein Doppelklick passt sie an den Inhalt an. „Bis hier fixieren“ lässt Spalten oder Zeilen beim Scrollen stehen. „Spalten ausblenden“ nimmt Spalten aus der Ansicht, die Datei behält sie.

## Teilen und Verbinden

„Spalte teilen …“ zerlegt eine Spalte an einem Trennzeichen in mehrere, „Spalten verbinden …“ fügt die ausgewählten zu einer zusammen.

## Ansicht je Datei

Semikolon merkt sich für jede Datei Spaltenbreiten, ausgeblendete und fixierte Spalten und Zeilen, Stil und Spaltentitel. Die Datei selbst bleibt davon unberührt.

# Suchen und Ersetzen

![Treffer werden beim Tippen markiert](docs/screenshots/2-suchen.png)

⌘F öffnet die Suche, ⌥⌘F zusätzlich das Ersetzen. Treffer werden schon beim Tippen markiert. Die Suche beachtet auf Wunsch Groß- und Kleinschreibung, verlangt die ganze Zelle, versteht reguläre Ausdrücke oder beschränkt sich auf die gewählten Spalten. ⌘G und ⇧⌘G springen weiter und zurück. Vor „Alle ersetzen“ zeigt die Leiste, wie viele Treffer es sind und was aus ihnen wird.

# Sortieren und Filtern

## Sortieren

Ein Doppelklick auf die Spaltennummer sortiert nach dieser Spalte, ein weiterer in die andere Richtung. Zahlen, auch mit Dezimalkomma, und Datumsangaben werden als solche verglichen. Sortieren stellt die Zeilen wirklich um; ⌘Z nimmt es zurück.

## Filtern

![Nur die Zeilen mit dem Ort Bonn](docs/screenshots/3-filter.png)

⇧⌘F öffnet die Filterleiste. Jede Bedingung gilt für eine Spalte: Text, Zahlen, Datum, leer, mehrfach vorkommend oder ein regulärer Ausdruck. Mit „ist einer von“ gibst du mehrere Werte an und bekommst dabei Vorschläge aus der Spalte. Mehrere Bedingungen müssen entweder alle zutreffen oder mindestens eine. Die Datei bleibt unverändert.

## Spaltenwerkzeuge

Das Symbol im Spaltenkopf öffnet die Werkzeuge der Spalte: Sortieren, Kurzinfos wie Anzahl, leere und verschiedene Werte, Minimum, Maximum, Summe und Mittelwert, bei Zahlen auch Median, Quartile, Standardabweichung und Varianz (als Stichprobe, geteilt durch n − 1) und der häufigste Wert, und eine Liste aller Werte, aus der du zum Filtern auswählst.

## Spalten analysieren

„Tabelle → Spalten analysieren“ legt für jede Spalte eine Zeile an und öffnet sie als neue, ungesicherte Tabelle, die du sortieren, filtern, kopieren oder sichern kannst. Sie zeigt den Typ (Ganzzahl, Dezimalzahl, Datum, Text, gemischt oder leer), wie viele Zellen gefüllt und leer sind, die verschiedenen Werte, Minimum, Maximum, Mittelwert und Median bei Zahlen, die kürzeste und längste Länge der Werte und Hinweise: Text zwischen Zahlen, Werte mit Leerzeichen am Rand, eine leere Spalte, nur ein Wert oder lauter verschiedene Werte (wohl ein Schlüssel). Nichts wird umgedeutet: Eine Spalte mit Postleitzahlen wie 01067 bleibt Text.

Wählst du mehrere Zellen aus, zeigt die Statusleiste Summe, Mittelwert und Median der Zahlen darunter.

## Pivot-Tabelle

„Tabelle → Pivot-Tabelle …“ fasst die Tabelle nach Werten zusammen und öffnet das Ergebnis als neue, ungesicherte Tabelle. Im Dialog wählst du:

- **Zeilen** (und optional „Dann nach“): die Spalte oder zwei Spalten, deren Werte die Zeilen ergeben.
- **Spalten:** optional eine Spalte, deren Werte zu Spaltenköpfen werden (bis zu 500 verschiedene Werte).
- **Werte** und **Rechenart:** die Spalte, aus der gerechnet wird, und Summe, Mittelwert, Minimum, Maximum, Median oder Anzahl. Ohne Wertespalte zählt die Pivot-Tabelle Zeilen. Werte, die keine Zahlen sind, und leere Zellen zählen bei den Rechenarten nicht mit; die Anzahl zählt alles Gefüllte.
- **Summen:** eine Gesamtspalte und eine Gesamtzeile, jeweils mit derselben Rechenart über alle Werte (der Mittelwert der Summenzeile ist also der Mittelwert aller Werte, nicht der Mittelwert der Mittelwerte).

Ist ein Filter gesetzt, werden nur die Zeilen ausgewertet, die er zeigt. Zeilen und Spalten sind sortiert wie beim Sortieren, Zahlen als Zahlen. Für alles, was der Dialog nicht kann, bleibt die SQL-Seitenleiste.

## Diagramm

„Tabelle → Diagramm …“ öffnet ein Diagramm als neuen Tab im Fenster. Es ist ein Schnappschuss der Tabelle beim Öffnen; ändert sich die Tabelle, steht im Tab „Die Tabelle hat sich geändert“, und „Aktualisieren“ liest sie neu ein. Was gezeigt wird, stellst du im Tab ein:

- **Art:** Säulen, Balken, Linie, Fläche, Kreis oder Streuung.
- **Beschriftung** und **Werte:** die Spalte für die Beschriftung und eine oder mehrere Spalten mit Zahlen. Mehrere Wertespalten ergeben mehrere Reihen. Ist die Beschriftung eine Datumsspalte, bekommen Linie und Fläche eine Zeitachse. Ohne Wertespalte zählt das Diagramm Zeilen.
- **Reihen:** eine Spalte, deren Werte die Reihen bilden, etwa Art A und Art B.
- **Rechenart:** Kommt eine Beschriftung mehrfach vor, wird sie zusammengefasst, mit Summe, Mittelwert, Minimum, Maximum, Median oder Anzahl, wie bei der Pivot-Tabelle.
- **Quelle:** die sichtbaren Zeilen der Tabelle oder die ausgewählten Zeilen.
- **Größte:** nur die 5, 10, 20 oder 50 größten Werte, der Rest als „Sonstige“ (bei Summe und Anzahl; sonst nur ein Hinweis). Mehr als 200 verschiedene Beschriftungen zeichnet Semikolon nicht, dann hilft „Größte“.
- **Reihenfolge:** nach Beschriftung (bei Daten nach Datum, bei Zahlen nach Zahl), nach Wert oder wie in der Tabelle.
- **Titel** und **Werte zeigen** (an Säulen und Balken).

Eine Streuung braucht Zahlen als Beschriftung (x) und als Wert (y) und zeichnet jede Zeile als Punkt, bis zu 20.000. „Sichern …“ schreibt das Diagramm als PNG oder PDF, immer auf Weiß und in fester Größe, „Kopieren“ legt es als Bild in die Zwischenablage.

## Datumsformat umwandeln

„Tabelle → Datumsformat umwandeln …“ schreibt die Datumswerte der ausgewählten Zellen in einem anderen Format, zum Beispiel 31.12.2026 als 2026-12-31. Wähle die Zellen oder ganze Spalten, dann im Dialog, wie gelesen und wie geschrieben wird:

- **Lesen als:** „Automatisch“ erkennt 31.12.2026, 2026-12-31 und 12/31/2026 (mit Schrägstrich steht der Monat vorn). Bei Werten wie 01/02/2026 legst du mit „Tag vor Monat“ oder „Monat vor Tag“ fest, was gemeint ist. Zweistellige Jahre unter 70 gelten als 20xx, die übrigen als 19xx.
- **Schreiben als:** ISO 8601, deutsch, amerikanisch, britisch, ausgeschrieben („31. Dezember 2026“) oder ein eigenes Muster aus Buchstaben wie yyyy, MM, dd, HH, mm und ss (zum Beispiel d.M.yy).
- **Uhrzeit:** Hatte der Wert eine Uhrzeit, bleibt sie erhalten (mit Sekunden nur, wenn es welche gab), oder sie fällt weg.

Die Vorschau zeigt einige Werte vorher und nachher und wie viele sich lesen lassen. Was kein gültiges Datum ist (etwa 29.02.2026), bleibt unverändert, ebenso Werte mit Zeitzone, damit nichts verloren geht. Umgewandelt wird in einem Schritt, den ⌘Z zurücknimmt.

## Nur das Sichtbare sichern

„Ablage → Sichtbares exportieren …“ (⇧⌘E) schreibt das Ergebnis von Filter und ausgeblendeten Spalten in eine neue Datei.

# SQL-Abfragen

## Fragen an die Tabelle

⌥⌘S öffnet rechts die SQL-Seitenleiste („Darstellung → SQL-Seitenleiste einblenden“). Oben stehen die offenen Tabellen mit ihren Spalten; ein Doppelklick auf einen Namen setzt ihn in die Abfrage, wo nötig mit Leerzeichen, in einer Spaltenliste (nach SELECT, GROUP BY, ORDER BY) mit Komma und Leerzeichen. Darunter tippst du die Abfrage, ⌘↩ führt sie aus. Schlüsselwörter, Funktionen, Namen, Zeichenketten, Zahlen und Kommentare werden eingefärbt. Der Trenner zwischen Liste und Abfrage lässt sich ziehen. Beim Tippen schlägt Semikolon passende Namen, Funktionen und Schlüsselwörter vor (mit Esc oder F5 holst du die Liste auch von Hand); nach `tabelle.` erscheinen nur deren Spalten. Das Symbol rechts in der Statusleiste blendet die Seitenleiste ein und aus. Links neben „Ausführen“ leert ein Symbol das Abfragefeld (⌘Z holt den Text zurück), das andere fügt die Zwischenablage ein. Fehlermeldungen von SQLite erscheinen auf Deutsch; das englische Original zeigt der Tooltip. Das Ergebnis öffnet sich als neue, ungesicherte Tabelle, die du sortieren, filtern oder als CSV sichern kannst. Solange du sie nicht verändert hast, lässt sie sich ohne Rückfrage schließen; eine Einstellung unter „Allgemein“ schaltet das ab.

![Ein Join über zwei Dateien: das Ergebnis öffnet als neue Tabelle](docs/screenshots/4-sql.png)

Semikolon nutzt dafür SQLite, du hast also `count()`, `min()`, `max()`, `sum()`, `avg()`, `GROUP BY`, `HAVING`, `ORDER BY`, `LIMIT`, `JOIN` und Unterabfragen. Möglich sind `SELECT`, `INSERT`, `UPDATE` und `DELETE`. `INSERT`, `UPDATE` und `DELETE` wirken nur auf die Tabelle des Fensters, in dem du die Anweisung ausführst, unter ihrem Namen oder als `data`. Das Ergebnis öffnet sich dann nicht als neue Tabelle: Die Tabelle selbst wird geändert, die geänderten Zellen sind farblich markiert, und ⌘Z macht die Anweisung in einem Schritt rückgängig (die Tabelle hat danach den Fokus, damit ⌘Z nicht den Text der Abfrage trifft). Eine Zahl, die sich nicht geändert hat, behält ihre Schreibweise, aus `0,04` wird also nicht `0.04`. Betrifft eine Anweisung mehr als 1000 Zeilen, fragt Semikolon vorher nach. Die Datei ändert sich erst, wenn du sicherst. Text sortiert SQL hier nach deutschen Regeln: `ORDER BY` stellt Umlaute zu ihrem Buchstaben („ähnlich“ vor „Apfel“), Gleichheit bleibt aber genau („Meier“ ist nicht „meier“). Mit `COLLATE NOCASE` ignorierst du die Groß- und Kleinschreibung, mit `COLLATE NATSORT` zusätzlich Zahlen im Text der Reihe nach (x2 vor x10). Das Uhr-Symbol neben dem Symbol zum Einfügen aus der Zwischenablage zeigt die letzten 50 Abfragen; ein Klick darauf setzt sie ins Eingabefeld. Die Zeilennummer `rowid` lässt sich nicht ändern. Neue Zeilen von `INSERT` kommen ans Ende der Tabelle.

## Namen

- Die Tabelle des Fensters steht oben in der Liste, mit dem Namen ihrer Datei (bereinigt) oder ihrem Alias, und heißt außerdem immer `data`. Beide Namen sind gleichwertig und lassen sich im selben Verbund verwenden. Andere offene Dateien heißen wie ihre Datei oder wie ihr Alias; so lassen sich auch mehrere Dateien verbinden.
- Spalten heißen wie in der Kopfzeile, wobei Leerzeichen und Sonderzeichen zu `_` werden („Artikel Nr“ wird `Artikel_Nr`). Ohne Kopfzeile oder bei leeren Namen heißen sie `column1`, `column2` und so weiter. `rowid` ist die Zeilennummer.
- Einen Alias vergibst du per Rechtsklick auf die Tabelle in der Liste („Alias festlegen …“). Er gilt für die Datei, auch beim nächsten Öffnen.
- Eine Spalte gilt als Zahl, wenn alle ihre Werte Zahlen sind (auch mit Dezimalkomma wie `0,04`); leere Werte sind dann NULL. Werte wie `01067` bleiben Text, so geht keine führende Null verloren.

# Skripte

Eigene Umformungen lassen sich als Skripte in jeder Sprache schreiben, die auf dem Mac läuft: Shell, Perl, Python, Ruby, Swift oder was sonst installiert ist. Sie liegen im Skriptordner, den „Skripte → Skriptordner öffnen“ im Finder zeigt, und erscheinen im Menü „Skripte“. Neue Skripte sind sofort da. Unterordner werden zu Untermenüs, eine Nummer vor dem Namen bestimmt nur die Reihenfolge: „01 Sortieren.sh“ heißt im Menü „Sortieren“. „Beispielskripte installieren …“ legt drei Beispiele in den Ordner.

Ein Skript bekommt die Tabelle als Text über die Standardeingabe und gibt eine Tabelle über die Standardausgabe zurück. Es muss ausführbar sein (im Terminal: chmod +x) und mit einer Zeile wie #!/bin/zsh beginnen. Ohne weitere Angaben bekommt es die ausgewählten Zellen, und sein Ergebnis ersetzt genau diese, von der linken oberen Zelle an; was darüber hinausgeht, bleibt, wie es war. Die Tabelle wächst, wenn das Ergebnis größer ist.

## Eingabe, Ausgabe und Format

Drei Zeilen am Anfang des Skripts, in seiner Kommentarschreibweise, ändern das:

- @input selection: die ausgewählten Zellen (so ohne Angabe)
- @input rows: die ausgewählten Zeilen ganz
- @input columns: die ausgewählten Spalten ganz, mit Kopfzeile
- @input table: die ganze Tabelle, mit Kopfzeile
- @input visible: die Tabelle, wie sie gerade gezeigt wird: gefiltert und sortiert, mit Kopfzeile
- @input none: nichts
- @output replace-selection: schreibt das Ergebnis ab der linken oberen Zelle der Eingabe (so ohne Angabe, außer bei @input table)
- @output replace-table: ersetzt die ganze Tabelle, auch mit anderer Zeilen- und Spaltenzahl (so ohne Angabe bei @input table)
- @output append-rows: hängt das Ergebnis als neue Zeilen unten an
- @output insert-column: fügt das Ergebnis als neue Spalten ein, Zeile für Zeile passend zur Eingabe: hinter der letzten ausgewählten Spalte, bei Zeilen oder der ganzen Tabelle am Ende
- @output new-table: öffnet das Ergebnis als neue Tabelle; die erste Zeile wird ihre Kopfzeile
- @output copy: legt das Ergebnis in die Zwischenablage
- @output none: verwirft das Ergebnis
- @format csv: Zeilen mit dem Trennzeichen der Datei und Anführungszeichen, wo sie nötig sind (so ohne Angabe)
- @format tsv: Zeilen mit Tabulatoren, bequem für awk und cut, solange keine Zelle einen Tabulator oder Zeilenumbruch enthält
- @format json: eine Liste von Objekten, deren Schlüssel die Spaltennamen aus der Kopfzeile sind, bequem für jq, Python oder Node; alle Werte sind Text. Ohne Kopfzeile ist es eine Liste von Listen. Das Skript gibt dieselbe Form zurück (Zahlen, Wahrheitswerte und null werden zu Text, Verschachteltes wieder zu JSON). Spalten, die es neu hinzufügt, stehen hinter den bekannten und sind alphabetisch geordnet, weil JSON keine Reihenfolge kennt

Ein Skript bekommt außerdem vier Argumente: den Pfad der Datei (leer, wenn sie keine hat), Zeile und Spalte der aktuellen Zelle (ab 1, die Kopfzeile zählt als Zeile 1), ob es eine Kopfzeile gibt (1 oder 0) und das Trennzeichen. So kann es die Kopfzeile auslassen oder eine Spalte ansprechen.

Ein Ergebnis einzusetzen ist ein Schritt („Skript: Name“), den ⌘Z zurücknimmt; die geänderten Zellen sind markiert, gesichert wird erst, wenn du es sagst. Endet ein Skript mit einem Fehler, zeigt Semikolon, was es auf die Fehlerausgabe geschrieben hat. Läuft ein Skript länger als eine Sekunde, erscheint ein Fenster mit der Schaltfläche „Abbrechen“; das Ergebnis wird dann verworfen (das Skript selbst läuft im Hintergrund zu Ende). Gibt ein Skript nichts zurück, bleibt die Tabelle, wie sie war. Ändert sich die Tabelle, während ein Skript läuft, wird das Ergebnis nicht eingesetzt, sondern als neue Tabelle angeboten.

> Skripte laufen außerhalb der Sandbox von Semikolon, mit deinen Rechten; sie können alles, was ein Programm im Terminal kann. Lege nur Skripte in den Ordner, denen du traust.

# Format und große Dateien

## Trennzeichen, Kodierung, Zeilenende

Semikolon erkennt beim Öffnen, wie eine Datei aufgebaut ist, und sichert sie genauso. Die Statusleiste zeigt Trennzeichen, Kodierung und Zeilenende; ein Klick darauf liest die Datei anders ein oder legt fest, wie sie gesichert wird. Dasselbe steht im Menü „Ablage“ unter „Neu einlesen mit“ und „Sichern mit“. Erscheinen Umlaute falsch, hilft eine andere Kodierung.

## Hinweise zur Datei

Haben Zeilen unterschiedlich viele Spalten, sind Anführungszeichen falsch gesetzt oder Zeichen nicht lesbar, nennt ein Balken über der Tabelle das Problem; „Zeigen“ springt zur Stelle.

## Teilen und Anhängen

„Datei teilen …“ verteilt die sichtbaren Zeilen auf mehrere Dateien, nach Zeilenzahl oder nach den Werten einer Spalte, auf Wunsch jede mit Kopfzeile. „Dateien anhängen …“ hängt die Zeilen anderer Dateien an; haben sie eine Kopfzeile, werden die Spalten nach den Namen zugeordnet.

## Große Dateien

Auch Dateien mit über einer Million Zeilen lassen sich bearbeiten. Beim Öffnen und Sortieren zeigt ein Balken den Fortschritt, gesichert wird im Hintergrund. Semikolon braucht dabei rund das Fünffache der Dateigröße an Arbeitsspeicher.

# Drucken und Einstellungen

## Drucken und PDF

⌘P druckt die Tabelle mit der Kopfzeile auf jeder Seite, wahlweise auf die Seitenbreite angepasst. Über den Druckdialog lässt sie sich auch als PDF sichern.

## Einstellungen

Unter ⌘, findest du zwei Reiter: „Allgemein“ mit der Standard-App, dem Trennzeichen beim Kopieren den Eingabevorschlägen und der Frage beim Schließen von Abfrageergebnissen, und „Darstellung“ mit Tabellenstil (Standard oder Kompakt), Spaltentiteln, Schrift, Schriftgröße, abwechselnd schattierten Zeilen, der Hervorhebung von Zeile und Spalte der aktuellen Zelle, jeweils einzeln zu wählen (anfangs aus, ein zarter Ton hilft in breiten Tabellen bei der Orientierung) und dem Verhalten der Rollbalken. Die Schrift änderst du auch direkt mit ⌘+ und ⌘−, ⌘0 kehrt zur Größe des Tabellenstils zurück; das gilt für alle Fenster.

## Datenschutz

Semikolon hat kein Tracking, keine Analyse und keine Werbung und baut selbst keine Verbindungen ins Internet auf; nur ein freiwilliges Trinkgeld läuft über den App Store. Deine Dateien und Einstellungen bleiben auf deinem Mac.

# Tastaturkürzel

## Dateien

| Neu | ⌘N |
| Öffnen | ⌘O |
| Sichern | ⌘S |
| Sichern unter | ⇧⌘S |
| Sichtbares exportieren | ⇧⌘E |
| Drucken | ⌘P |
| Einstellungen | ⌘, |
| Schrift größer, kleiner, Standardgröße | ⌘+, ⌘−, ⌘0 |

## Bearbeiten

| Widerrufen, Wiederholen | ⌘Z, ⇧⌘Z |
| Zum Anfang, Ende der Zeile | Pos1, Ende oder ⌘←, ⌘→ |
| Zum Anfang, Ende der Spalte | ⌘Pos1, ⌘Ende oder ⌘↑, ⌘↓ |
| Zeile darüber, darunter einfügen | ⌥⌘↑, ⌥⌘↓ |
| Spalte links, rechts einfügen | ⌥⌘←, ⌥⌘→ |
| Zeilen oder Spalten verschieben | ⌃⌘ Pfeile |
| Duplizieren | ⌘D |
| Zeilen löschen | ⌘⌫ |
| Nächste, vorherige Änderung | ⌥⌘G, ⇧⌥⌘G |
| SQL-Seitenleiste ein-, ausblenden | ⌥⌘S |
| SQL-Abfrage ausführen | ⌘↩ |
| Spalten löschen | ⌥⌘⌫ |

## Suchen und Ansicht

| Suchen | ⌘F |
| Suchen und Ersetzen | ⌥⌘F |
| Weitersuchen, rückwärts | ⌘G, ⇧⌘G |
| Filtern | ⇧⌘F |
| Erste Zeile als Kopfzeile | ⇧⌘H |
| Hilfe | ⌘? |
