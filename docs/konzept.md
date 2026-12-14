# Semikolon: Konzept

Ein CSV-Leser und -Editor für den Mac, ohne Abo. Vorbild ist Modern CSV (dessen neue Version aufs Abo umstellt); nachgebaut wird nicht alles, sondern zuerst das Grundlegende, danach schrittweise mehr.

## Grundsätze

- Die Datei wird nur mit ⌘S verändert, und dann so wenig wie möglich: Trennzeichen, Kodierung, Zeilenende und Schlussumbruch bleiben.
- Alles ist Text. Keine Typerkennung, keine Umwandlung von Zahlen oder Datumsangaben.
- Große Dateien sollen flüssig bleiben.
- Aufbau und Bedienung wie die anderen Apps: AppKit, Apple-Vorbilder (Numbers, Xcode), keine springenden Layouts.

## Reihenfolge

1. **Grundgerüst (Build 1):** Öffnen, Tabelle, Zelle bearbeiten, Sichern, Widerrufen.
2. **Zeilen und Spalten einfügen und löschen (Build 3, fertig).** Noch offen: verschieben; Auswahl von Bereichen; Kopieren und Einsetzen von Bereichen.
3. **Erste Zeile als Kopfzeile (Build 5, fertig).** Seit Build 6 eigenes Gitter im Stil von Modern CSV mit Zellauswahl, Überschriften direkt änderbar, Statusleiste. Offen: Spaltenbreiten merken; Trennzeichen und Kodierung wählen (neu öffnen mit …).
4. Suchen und Ersetzen (auch mit regulären Ausdrücken), Gehe zu Zeile.
5. Sortieren, Filtern, Duplikate.
6. Mehrere Tabellen in Tabs, Zustand pro Datei, Sitzung wie in der Schreibmaschine.
7. Lange Fassung später: Spaltenstatistik, Formeln, Export in andere Formate.

## Offen

- Bedienungshilfen (VoiceOver) für das selbst gezeichnete Gitter.
- Handbuch, App-Store-Texte, Datenschutzerklärung. (App- und Dokumentsymbol gibt es seit Build 4.)

## Farben

Akzentfarbe Froschgrün: `#4C8C0A` hell, `#8CCB2F` dunkel. Kopfzeile, gewählte Zelle und Auswahlbereich sind Töne davon (`GridColors`), das Symbol nutzt denselben Ton. Eigene Farben statt derer von Modern CSV.
