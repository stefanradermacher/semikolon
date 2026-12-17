# Semikolon – Entwicklerdokumentation

Stand der Entwicklung, Bauen, Projektaufbau und Verhalten im Einzelnen. Pfade gelten ab dem Projektordner. Die Einstiegsseiten sind [README.md](../README.md) (Englisch) und [README.de.md](../README.de.md).

CSV-Leser und -Editor für macOS 15+, gebaut mit AppKit. Für Tabellen aus Text: öffnen, ansehen, Zellen ändern, sichern, ohne dass die Datei dabei umgebaut wird. Vorbild ist Modern CSV; der Funktionsumfang wächst Schritt für Schritt (siehe `docs/konzept.md`).

Semikolon ist quelloffen (Apache-Lizenz 2.0, siehe `LICENSE`), werbefrei und übermittelt keine Daten: kein Tracking, keine Analyse, selbst keine Verbindungen ins Internet; nur ein freiwilliges Trinkgeld läuft über den App Store. Nicht Teil des lizenzierten Werks sind die Kennzeichen des Projekts (`TRADEMARKS.md`); `NOTICE` ist bei jeder Weitergabe mitzuführen.

Die Oberfläche gibt es auf Deutsch und Englisch. Die Texte liegen im String-Katalog `Resources/Localizable.xcstrings`; die Schlüssel sind die deutschen Sätze.

## Stand

- Öffnet `.csv` und `.tsv`, öffnet auf Wunsch auch andere Textdateien mit Trennzeichen (etwa `.txt`, `.tab`, `.psv`, `.dsv`), erkennt Trennzeichen (Komma, Semikolon, Tabulator, senkrechter Strich), Zeichenkodierung (UTF-8 mit und ohne BOM, UTF-16, Windows-1252, ISO Latin 1) und Zeilenende.
- **Gitter** (`SheetView.swift`, `GridViews.swift`, selbst gezeichnet, Vorbild Modern CSV): Spalten ab 0 nummeriert oder mit Buchstaben, die erste Zeile als fixierte Kopfzeile (Kopfzeile und Auswahl in Tönen der Akzentfarbe Froschgrün) (Zeile 0), darunter ab 1; das Gitter füllt das Fenster auch über die Daten hinaus, und wer dort tippt, vergrößert die Tabelle. Auch große Dateien bleiben flüssig, gezeichnet wird nur das Sichtbare.
- **Auswahl und Bearbeiten:** eine Zelle oder ein Rechteck (Ziehen, ⇧-Klick, ⇧-Pfeile), ganze Zeilen und Spalten über die Nummern. Tippen ersetzt den Inhalt, ↩ oder Doppelklick bearbeitet ihn, ↩ und ⇥ gehen weiter, Esc verwirft, ⌫ leert die Auswahl. Jede Änderung lässt sich widerrufen.
- **Spaltenbreiten:** an der Trennlinie im Nummernkopf ziehen, Doppelklick passt an den Inhalt an.
- **Tabellenstil** (Darstellung → Tabellenstil): Standard mit luftigen Zeilen wie in Modern CSV oder Kompakt. Die Voreinstellung steht in den Einstellungen (⌘,, anfangs Standard); im Menü gewählt, gilt der Stil nur für dieses Fenster.
- **Schrift** der Tabelle: in den Einstellungen wählbar, voreingestellt die Systemschrift; die Größe folgt dem Tabellenstil, die Spaltenbreiten wachsen mit.
- **Spaltentitel:** Zahlen ab 0 oder Buchstaben wie in Excel (A … Z, AA, AB). Voreinstellung in den Einstellungen (anfangs Zahlen), je Fenster unter Darstellung → Spaltentitel.
- **Bearbeiten:** Kopieren, Ausschneiden und Einsetzen (auch mit Numbers und Excel); Zeilen und Spalten verschieben (⌃⌘-Pfeile oder am Kopf ziehen), duplizieren (⌘D), mit ⌘-Klick mehrere wählen; Spalten teilen und verbinden. Die Befehle stehen auch im Kontextmenü der Zeilen- und Spaltenköpfe und der Zellen; welches Trennzeichen beim Kopieren verwendet wird, steht in den Einstellungen.
- **Suchen und Ersetzen** (⌘F, ⌥⌘F): Treffer werden beim Tippen markiert, auch mit regulären Ausdrücken.
- **Sortieren:** Doppelklick auf die Spaltennummer; Zahlen, auch mit Dezimalkomma, und Datumsangaben werden erkannt. Die Zeilen werden wirklich umgestellt.
- **Große Dateien:** auch über eine Million Zeilen; Suchen und Filtern nutzen alle Kerne, beim Öffnen und Sortieren zeigt ein Balken den Fortschritt, gesichert wird im Hintergrund.
- **Filtern** (⇧⌘F): mehrere Bedingungen je Spalte für Text, Zahlen und Datum, leer, mehrfach, RegEx, sowie „ist einer von“ und „enthält einen von“ mit Wertmarken (↩, ⇥ oder Semikolon) und Vorschlägen aus der Spalte. Die Datei bleibt unverändert.
- **Spalten ausblenden** und **Sichtbares exportieren** (⇧⌘E) als eigene Datei.
- **Tabs:** Weitere Dateien öffnen sich als Tabs im selben Fenster; beim Start erscheinen nur die Dateien, die du öffnest, nicht die vom letzten Mal.
- **Standard-App:** Semikolon registriert sich für CSV und TSV und bietet nach einigen Tagen Nutzung an, die Standard-App zu werden (höchstens zweimal). In den Einstellungen lässt sich das für beide zusammen festlegen und zurücknehmen. Das geht erst ab macOS 26.4: Vorher lehnt macOS die Anfrage einer App in der Sandbox ab (`lsd`: „Unentitled request to set default handler“, Fehler -54; für 26.0 bis 26.3 angenommen). Dort zeigen die Einstellungen statt der Knöpfe den Weg über den Finder, und der Balken entfällt. Lehnt ein neueres System ab, gilt das bis zum nächsten macOS-Update (`DefaultAppPermission.swift`). Zum Ansehen: mit `-defaultApp.refusedVersion <laufende Version, etwa 27.3.0>` starten.
- **Zeilennummern** rechtsbündig mit Tausendertrennzeichen; die **Rollbalken** bleiben sichtbar, in den Einstellungen umstellbar auf das Verhalten von macOS.
- **Spaltenwerkzeuge:** Das Symbol im Spaltenkopf öffnet Sortieren, Kurzinfos (Anzahl, leer, verschieden, Minimum, Maximum, Summe, Mittelwert) und eine Werteliste zum Filtern.
- **Fixieren:** Spalten und Zeilen bleiben beim Scrollen stehen („Bis hier fixieren“ im Kontextmenü).
- **Eingabevorschläge** beim Tippen aus den Werten der Spalte, abschaltbar.
- **Ansicht je Datei:** Spaltenbreiten, ausgeblendete und fixierte Spalten und Stil werden je Datei gemerkt; die Datei selbst bleibt unberührt.
- **Dateiformat:** Trennzeichen, Kodierung und Zeilenende werden erkannt und lassen sich wählen, beim Einlesen wie beim Sichern.
- **Fehlerhafte Dateien:** Ein Hinweisbalken nennt ungleiche Zeilen, falsche Anführungszeichen und unlesbare Zeichen und springt hin.
- **Änderungen von außen** werden neu geladen; bei eigenen Änderungen fragt Semikolon nach.
- **Markdown und HTML:** Auswahl als Tabelle kopieren, solche Tabellen auf Zellen einsetzen.
- **Teilen und anhängen:** Eine Datei nach Zeilenzahl oder Spaltenwerten aufteilen (jede mit Kopfzeile), andere Dateien nach Spaltennamen anhängen.
- **Drucken und PDF** mit Kopfzeile auf jeder Seite, wahlweise auf Seitenbreite.
- Duplizieren, Umbenennen und Öffnen durch Hineinziehen.
- **Statusleiste:** Zeilen und Spalten, Größe der Auswahl, Zellenlänge, Trennzeichen, Kodierung, Zeilenende.
- **Zeilen und Spalten** (Menü Tabelle): einfügen darüber/darunter und links/rechts, so viele wie ausgewählt sind, und die ausgewählten löschen (⌘⌫ für Zeilen, ⌥⌘⌫ für Spalten).
- **Kopfzeile** (Tabelle → Erste Zeile als Kopfzeile, ⇧⌘H): voreingestellt eingeschaltet. Das betrifft nur die Anzeige; wo sie ausgeschaltet wurde, merkt sich die App pro Dateipfad.
- Gesichert wird nur mit ⌘S, mit Trennzeichen, Kodierung, Zeilenende und Zeilenumbruch am Ende wie in der Datei. Felder bekommen nur Anführungszeichen, wenn nötig.

## Handbuch

Die Texte liegen in `docs/handbuch/de.md` und `en.md`, die Bildschirmfotos in `docs/screenshots`. `swift scripts/make_manual.swift` (mit `en` die englische Fassung) erzeugt das PDF in `docs/` und legt eine Kopie in `Resources/`, von wo „Hilfe → Semikolon-Handbuch“ es öffnet.

## Bauen

```sh
./build.sh              # baut nach ./build und installiert nach /Applications
./build.sh --no-install # nur bauen
./build.sh --adhoc      # ad hoc signieren, auch wenn Config/Local.xcconfig ein Team nennt
```

Zum Signieren mit Entwicklerkonto `Config/Local.xcconfig.example` als `Config/Local.xcconfig` kopieren und die Team-ID eintragen. Vor jedem Neubau nach Änderungen `./scripts/bump-build.sh` ausführen und die Nummer mitcommitten. Das Archiv für den App Store baut `./scripts/archive.sh`: im Organizer von Xcode („Semikolon ‹Version› (‹Build›)“), mit einer Prüfung von Version, Architekturen, Team und Berechtigungen. Gebaute Kopien (aus `build.sh` und dem Archiv) melden die Skripte bei macOS wieder ab, damit sie nicht neben der installierten App in „Öffnen mit“ stehen.

## Vorschaubild für GitHub

`./scripts/make_social_preview.sh` erzeugt `docs/social-preview.png` (1280 × 640 Pixel) aus dem App-Symbol, dem Namen, dem Claim, dem Monogramm und einem englischen Screenshot. Nötig sind `rsvg-convert` und ImageMagick (`brew install librsvg imagemagick`). Hochgeladen wird das Bild von Hand unter Settings → General → Social preview des Repositories. Ändern sich Claim oder Screenshot, die Werte oben im Skript anpassen, neu erzeugen und neu hochladen.
