<p align="center">
  <img src="Resources/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" alt="App-Symbol von Semikolon" width="128">
</p>

<h1 align="center">Semikolon</h1>

<p align="center">Ein kostenloser, quelloffener CSV- und TSV-Editor für macOS. Ansehen, ändern, auswerten, und deine Daten bleiben, wie sie sind.</p>

<p align="center">
  <strong>Bald im Mac App Store</strong>
</p>

<p align="center">
  <a href="https://stefanradermacher.com/projects/semikolon">Website</a> ·
  <a href="docs/Semikolon-Handbuch.pdf">Handbuch</a> ·
  <a href="README.md">English</a>
</p>

![Eine Bestellliste, führende Nullen bei PLZ und Artikelnummer bleiben erhalten](docs/screenshots/store/de/1-tabelle.png)

## Worum es geht

Eine Tabellenkalkulation deutet beim Öffnen gern um: Führende Nullen verschwinden, aus Artikelnummern wird ein Datum, aus langen Ziffernfolgen eine Potenzzahl. Semikolon zeigt jede Zelle so, wie sie in der Datei steht, und schreibt nur, wenn du sicherst.

## Funktionen

- **Die Datei bleibt, wie sie ist:** Trennzeichen, Kodierung und Zeilenende werden erkannt und beim Sichern beibehalten.
- **Große Dateien:** auch Tabellen mit über einer Million Zeilen bleiben bedienbar.
- **Filtern:** mehrere Bedingungen für Text, Zahlen und Datum, ohne die Datei zu ändern.
- **Suchen und Ersetzen:** mit Treffern schon beim Tippen, auch mit regulären Ausdrücken.
- **Spaltenwerkzeuge:** Anzahl, Minimum, Maximum, Summe, Mittelwert, Median, Quartile, Standardabweichung und alle Werte einer Spalte; „Spalten analysieren“ liefert eine Zeile mit Kennzahlen je Spalte.
- **Auswertung:** Pivot-Tabellen, Diagramme (Säulen, Balken, Linie, Fläche, Kreis, Streuung) als Tab, Summe, Mittelwert und Median der Auswahl in der Statusleiste.
- **Datumsformate:** Datumswerte in ein anderes Format umwandeln, mit Vorschau.
- **Bearbeiten:** Zeilen und Spalten einfügen, verschieben, duplizieren, teilen und verbinden, mit Widerrufen.
- **SQL:** Tabellen abfragen, auch mehrere Dateien mit JOIN; INSERT, UPDATE und DELETE ändern die Tabelle des Fensters, markiert und widerrufbar.
- **Skripte:** eigene Skripte in jeder Sprache (Shell, Python, Perl …) formen Auswahl, Spalten oder die ganze Tabelle um, mit CSV, TSV oder JSON; ein Schritt zum Widerrufen.
- **Nur lesen:** eine Tabelle gegen versehentliches Ändern sperren, je Datei gemerkt.
- **Orientierung:** Zeile und Spalte der aktuellen Zelle lassen sich hervorheben, jeweils einzeln (Einstellungen).
- **Fehlerhinweise:** ungleiche Zeilen, falsche Anführungszeichen und unlesbare Zeichen.
- **Teilen und anhängen:** Dateien nach Zeilenzahl oder Spaltenwerten teilen und wieder anhängen.

![Gefilterte Zeilen mit Filterleiste](docs/screenshots/store/de/3-filter.png)

![Spaltenwerkzeuge mit Kurzinfos und Werteliste](docs/screenshots/store/de/4-spalte.png)

![Join über zwei Dateien in der SQL-Seitenleiste, das Ergebnis als neue Tabelle](docs/screenshots/store/de/6-sql.png)

## Voraussetzungen

- macOS 15 oder neuer
- Deutsch und Englisch

Semikolon wird kostenlos sein, mit allen Funktionen. Keine Werbung, keine Abonnements. Die optionalen In-App-Käufe sind freiwillige Trinkgelder und schalten nichts frei.

## Datenschutz

Kein Tracking, keine Analyse, keine Datensammlung. Semikolon baut selbst keine Verbindung ins Internet auf; nur das freiwillige Trinkgeld läuft über den App Store. Deine Dateien und Einstellungen bleiben auf deinem Mac. Siehe [Datenschutzerklärung](https://stefanradermacher.com/projects/semikolon/datenschutz).

## Dokumentation und Hilfe

- [Handbuch](docs/Semikolon-Handbuch.pdf), auch in der App unter „Hilfe“
- [Hilfe](https://stefanradermacher.com/projects/semikolon/support)
- [Fehler melden oder Funktion vorschlagen](https://github.com/stefanradermacher/semikolon/issues) (bitte keine vertraulichen Daten anhängen)

## Selbst bauen

Nötig ist Xcode 27 oder neuer. `Semikolon.xcodeproj` öffnen und ⌘R drücken, oder ohne Xcode-Oberfläche und ohne Installation:

```sh
./build.sh --no-install
```

Die App liegt dann unter `build/Semikolon.app`. Ohne `--no-install` installiert das Skript sie außerdem nach `/Applications`. Ein Entwicklerkonto ist nicht nötig. Alles Weitere steht in der [Entwicklerdokumentation](docs/development.md).

Die offizielle fertige App wird es nur im Mac App Store geben.

## Lizenz und Kennzeichen

Der Quellcode steht unter der [Apache-Lizenz 2.0](LICENSE). Der Name „Semikolon“, das App- und das Dokumentsymbol und das Skript, das sie zeichnet sind nicht Teil des lizenzierten Werks; siehe [TRADEMARKS.md](TRADEMARKS.md) und [NOTICE](NOTICE).

---

**[SR Projects](https://stefanradermacher.com/projects/)** · Kleine, schnelle Werkzeuge. Ohne Tracking. Ohne Werbung. Ohne Schnickschnack.

Ebenfalls von SR Projects: [Leser](https://github.com/stefanradermacher/leser), ein PDF-Betrachter, und [Motiv](https://github.com/stefanradermacher/motiv), ein Bildbetrachter für macOS.
