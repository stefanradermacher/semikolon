# Semikolon

CSV-Leser und -Editor für macOS 15+, gebaut mit AppKit. Für Tabellen aus Text: öffnen, ansehen, Zellen ändern, sichern, ohne dass die Datei dabei umgebaut wird. Vorbild ist Modern CSV; der Funktionsumfang wächst Schritt für Schritt (siehe `docs/konzept.md`).

Semikolon ist quelloffen (Apache-Lizenz 2.0, siehe `LICENSE`), werbefrei und übermittelt keine Daten: kein Tracking, keine Analyse, keine Netzwerkverbindungen. Nicht Teil des lizenzierten Werks sind die Kennzeichen des Projekts (`TRADEMARKS.md`); `NOTICE` ist bei jeder Weitergabe mitzuführen.

Die Oberfläche gibt es auf Deutsch und Englisch. Die Texte liegen im String-Katalog `Resources/Localizable.xcstrings`; die Schlüssel sind die deutschen Sätze.

## Stand

- Öffnet `.csv` und `.tsv`, erkennt Trennzeichen (Komma, Semikolon, Tabulator, senkrechter Strich), Zeichenkodierung (UTF-8 mit und ohne BOM, UTF-16, Windows-1252, ISO Latin 1) und Zeilenende.
- Zeigt die Datei als Tabelle mit Zeilennummern und Spaltenbuchstaben; Zellen sind per Doppelklick bearbeitbar, jede Änderung lässt sich widerrufen.
- **Zeilen und Spalten** (Menü Tabelle): einfügen darüber/darunter und links/rechts, so viele wie ausgewählt sind, und ausgewählte löschen (⌘⌫ für Zeilen, ⌥⌘⌫ für Spalten). Zeilen wählt man über die Zeilennummer, Spalten über den Spaltenbuchstaben; ohne Auswahl kommt die neue Zeile oder Spalte an den Anfang (darüber, links) oder ans Ende (darunter, rechts). Jeder Befehl ist ein Widerrufen-Schritt.
- **Kopfzeile** (Tabelle → Erste Zeile als Kopfzeile, ⇧⌘H): Die erste Zeile erscheint dann als Spaltenüberschrift statt als Tabellenzeile, die Zeilennummern beginnen darunter bei 1. Leere Überschriften bleiben A, B, C. Das betrifft nur die Anzeige, die Datei bleibt unverändert; die App merkt sich die Wahl pro Datei (nach Pfad). Die Überschriften selbst lassen sich ändern, wenn man die Kopfzeile ausschaltet.
- Gesichert wird nur mit ⌘S, mit Trennzeichen, Kodierung, Zeilenende und Zeilenumbruch am Ende wie in der Datei. Felder bekommen nur Anführungszeichen, wenn nötig.

## Bauen

```sh
./build.sh              # baut nach ./build und installiert nach /Applications
./build.sh --no-install # nur bauen
./build.sh --adhoc      # ad hoc signieren, auch wenn Config/Local.xcconfig ein Team nennt
```

Zum Signieren mit Entwicklerkonto `Config/Local.xcconfig.example` als `Config/Local.xcconfig` kopieren und die Team-ID eintragen. Vor jedem Neubau nach Änderungen `./scripts/bump-build.sh` ausführen und die Nummer mitcommitten. Das Archiv für den App Store baut `./scripts/archive.sh`: im Organizer von Xcode („Semikolon ‹Version› (‹Build›)“), mit einer Prüfung von Version, Architekturen, Team und Berechtigungen. Gebaute Kopien (aus `build.sh` und dem Archiv) melden die Skripte bei macOS wieder ab, damit sie nicht neben der installierten App in „Öffnen mit“ stehen.
