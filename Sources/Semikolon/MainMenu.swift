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

/// The menu bar, built in code.
enum MainMenu {
    static func build() -> NSMenu {
        let name = ProcessInfo.processInfo.processName
        let menu = NSMenu()

        let app = submenu(of: menu, title: name)
        app.addItem(item(String(localized: "Über \(name)"), #selector(AppDelegate.showAbout(_:))))
        app.addItem(.separator())
        app.addItem(item(String(localized: "Einstellungen …"), #selector(AppDelegate.showSettings(_:)), ","))
        app.addItem(.separator())
        let services = submenu(of: app, title: String(localized: "Dienste"))
        NSApp.servicesMenu = services
        app.addItem(.separator())
        app.addItem(item(String(localized: "\(name) ausblenden"), #selector(NSApplication.hide(_:)), "h"))
        app.addItem(item(String(localized: "Andere ausblenden"), #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]))
        app.addItem(item(String(localized: "Alle einblenden"), #selector(NSApplication.unhideAllApplications(_:))))
        app.addItem(.separator())
        app.addItem(item(String(localized: "\(name) beenden"), #selector(NSApplication.terminate(_:)), "q"))

        let file = submenu(of: menu, title: String(localized: "Ablage"))
        file.addItem(item(String(localized: "Neu"), #selector(NSDocumentController.newDocument(_:)), "n"))
        file.addItem(item(String(localized: "Öffnen …"), #selector(NSDocumentController.openDocument(_:)), "o"))
        file.addItem(.separator())
        file.addItem(item(String(localized: "Schließen"), #selector(NSWindow.performClose(_:)), "w"))
        file.addItem(item(String(localized: "Sichern"), #selector(NSDocument.save(_:)), "s"))
        file.addItem(item(String(localized: "Sichern unter …"), #selector(NSDocument.saveAs(_:)), "s", [.command, .shift]))
        file.addItem(item(String(localized: "Duplizieren"), #selector(CSVDocument.duplicateTable(_:))))
        file.addItem(item(String(localized: "Umbenennen …"), #selector(NSDocument.rename(_:))))
        file.addItem(item(String(localized: "Im Texteditor öffnen"), #selector(TableWindowController.openInTextEditor(_:))))
        file.addItem(item(String(localized: "Nur lesen"), #selector(TableWindowController.toggleReadOnly(_:))))
        file.addItem(item(String(localized: "Sichtbares exportieren …"), #selector(TableWindowController.exportVisible(_:)), "e", [.command, .shift]))
        file.addItem(.separator())
        file.addItem(item(String(localized: "Papierformat …"), #selector(NSDocument.runPageLayout(_:)), "p", [.command, .shift]))
        file.addItem(item(String(localized: "Drucken …"), #selector(NSDocument.printDocument(_:)), "p"))
        file.addItem(item(String(localized: "Zurück zur gesicherten Version"), #selector(NSDocument.revertToSaved(_:))))
        file.addItem(.separator())
        file.addItem(item(String(localized: "Dateien anhängen …"), #selector(TableWindowController.appendFiles(_:))))
        file.addItem(item(String(localized: "Datei teilen …"), #selector(TableWindowController.splitFile(_:))))
        file.addItem(.separator())
        let reread = submenu(of: file, title: String(localized: "Neu einlesen mit"))
        FormatMenu.reread(.delimiter).forEach(reread.addItem)
        reread.addItem(.separator())
        FormatMenu.reread(.encoding).forEach(reread.addItem)
        let save = submenu(of: file, title: String(localized: "Sichern mit"))
        FormatMenu.save(.delimiter).forEach(save.addItem)
        save.addItem(.separator())
        FormatMenu.save(.encoding).forEach(save.addItem)
        save.addItem(.separator())
        FormatMenu.save(.lineEnding).forEach(save.addItem)

        let edit = submenu(of: menu, title: String(localized: "Bearbeiten"))
        edit.addItem(item(String(localized: "Widerrufen"), Selector(("undo:")), "z"))
        edit.addItem(item(String(localized: "Wiederholen"), Selector(("redo:")), "z", [.command, .shift]))
        edit.addItem(.separator())
        edit.addItem(item(String(localized: "Ausschneiden"), #selector(NSText.cut(_:)), "x"))
        edit.addItem(item(String(localized: "Kopieren"), #selector(NSText.copy(_:)), "c"))
        edit.addItem(item(String(localized: "Als Markdown kopieren"), #selector(CellsView.copyAsMarkdown(_:))))
        edit.addItem(item(String(localized: "Als HTML kopieren"), #selector(CellsView.copyAsHTML(_:))))
        edit.addItem(item(String(localized: "Einsetzen"), #selector(NSText.paste(_:)), "v"))
        edit.addItem(item(String(localized: "Alles auswählen"), #selector(NSText.selectAll(_:)), "a"))

        edit.addItem(.separator())
        edit.addItem(.separator())
        edit.addItem(item(String(localized: "Nächste Änderung"), #selector(TableWindowController.goToNextChange(_:)), "g", [.command, .option]))
        edit.addItem(item(String(localized: "Vorherige Änderung"), #selector(TableWindowController.goToPreviousChange(_:)), "g", [.command, .option, .shift]))
        edit.addItem(item(String(localized: "Alle Änderungen verwerfen"), #selector(TableWindowController.discardAllChanges(_:))))
        edit.addItem(.separator())
        let find = submenu(of: edit, title: String(localized: "Suchen"))
        find.addItem(item(String(localized: "Suchen …"), #selector(TableWindowController.showFind(_:)), "f"))
        find.addItem(item(String(localized: "Suchen und Ersetzen …"), #selector(TableWindowController.showReplace(_:)), "f", [.command, .option]))
        find.addItem(item(String(localized: "Weitersuchen"), #selector(TableWindowController.findNext(_:)), "g"))
        find.addItem(item(String(localized: "Rückwärts suchen"), #selector(TableWindowController.findPrevious(_:)), "g", [.command, .shift]))

        let view = submenu(of: menu, title: String(localized: "Darstellung"))
        let styles = submenu(of: view, title: String(localized: "Tabellenstil"))
        styles.addItem(item(String(localized: "Standard"), #selector(TableWindowController.useStandardStyle(_:))))
        styles.addItem(item(String(localized: "Kompakt"), #selector(TableWindowController.useCompactStyle(_:))))

        let labels = submenu(of: view, title: String(localized: "Spaltentitel"))
        labels.addItem(item(String(localized: "Zahlen (0, 1, 2)"), #selector(TableWindowController.useColumnNumbers(_:))))
        labels.addItem(item(String(localized: "Buchstaben (A, B, C)"), #selector(TableWindowController.useColumnLetters(_:))))
        view.addItem(.separator())
        view.addItem(item(String(localized: "Änderungen hervorheben"), #selector(TableWindowController.toggleChangeMarks(_:))))
        view.addItem(item(String(localized: "SQL-Seitenleiste einblenden"), #selector(TableWindowController.toggleSQLSidebar(_:)), "s", [.command, .option]))
        view.addItem(.separator())
        view.addItem(item(String(localized: "Schrift vergrößern"), #selector(TableWindowController.makeTextBigger(_:)), "+"))
        view.addItem(item(String(localized: "Schrift verkleinern"), #selector(TableWindowController.makeTextSmaller(_:)), "-"))
        view.addItem(item(String(localized: "Standardgröße"), #selector(TableWindowController.useStandardTextSize(_:)), "0"))

        let table = submenu(of: menu, title: String(localized: "Tabelle"))
        table.addItem(item(String(localized: "Erste Zeile als Kopfzeile"), #selector(TableWindowController.toggleHeaderRow(_:)), "h", [.command, .shift]))
        table.addItem(.separator())
        let option: NSEvent.ModifierFlags = [.command, .option]
        let up = String(UnicodeScalar(NSUpArrowFunctionKey)!), down = String(UnicodeScalar(NSDownArrowFunctionKey)!)
        let left = String(UnicodeScalar(NSLeftArrowFunctionKey)!), right = String(UnicodeScalar(NSRightArrowFunctionKey)!)
        table.addItem(item(String(localized: "Zeile darüber einfügen"), #selector(TableWindowController.insertRowAbove(_:)), up, option))
        table.addItem(item(String(localized: "Zeile darunter einfügen"), #selector(TableWindowController.insertRowBelow(_:)), down, option))
        let move: NSEvent.ModifierFlags = [.command, .control]
        table.addItem(item(String(localized: "Zeilen nach oben verschieben"), #selector(TableWindowController.moveRowsUp(_:)), up, move))
        table.addItem(item(String(localized: "Zeilen nach unten verschieben"), #selector(TableWindowController.moveRowsDown(_:)), down, move))
        table.addItem(item(String(localized: "Ausgewählte Zeilen löschen"), #selector(TableWindowController.deleteSelectedRows(_:)), "\u{8}", .command))
        table.addItem(.separator())
        table.addItem(item(String(localized: "Spalte links einfügen"), #selector(TableWindowController.insertColumnLeft(_:)), left, option))
        table.addItem(item(String(localized: "Spalte rechts einfügen"), #selector(TableWindowController.insertColumnRight(_:)), right, option))
        table.addItem(item(String(localized: "Spalten nach links verschieben"), #selector(TableWindowController.moveColumnsLeft(_:)), left, move))
        table.addItem(item(String(localized: "Spalten nach rechts verschieben"), #selector(TableWindowController.moveColumnsRight(_:)), right, move))
        table.addItem(item(String(localized: "Ausgewählte Spalten löschen"), #selector(TableWindowController.deleteSelectedColumns(_:)), "\u{8}", option))
        table.addItem(.separator())
        table.addItem(item(String(localized: "Zeilen duplizieren"), #selector(TableWindowController.duplicateSelection(_:)), "d"))
        table.addItem(.separator())
        table.addItem(item(String(localized: "Filtern …"), #selector(TableWindowController.showFilterBar(_:)), "f", [.command, .shift]))
        table.addItem(item(String(localized: "Filter entfernen"), #selector(TableWindowController.removeFilter(_:))))
        table.addItem(item(String(localized: "Aufsteigend sortieren"), #selector(TableWindowController.sortAscending(_:))))
        table.addItem(item(String(localized: "Absteigend sortieren"), #selector(TableWindowController.sortDescending(_:))))
        table.addItem(.separator())
        table.addItem(item(String(localized: "Spaltenwerkzeuge …"), #selector(TableWindowController.showColumnTools(_:))))
        table.addItem(item(String(localized: "Spalten analysieren"), #selector(TableWindowController.analyzeColumns(_:))))
        table.addItem(item(String(localized: "Diagramm …"), #selector(TableWindowController.showChart(_:))))
        table.addItem(item(String(localized: "Pivot-Tabelle …"), #selector(TableWindowController.makePivotTable(_:))))
        table.addItem(item(String(localized: "Datumsformat umwandeln …"), #selector(TableWindowController.convertDates(_:))))
        table.addItem(item(String(localized: "Spalten bis zur Auswahl fixieren"), #selector(TableWindowController.freezeColumns(_:))))
        table.addItem(item(String(localized: "Zeilen bis zur Auswahl fixieren"), #selector(TableWindowController.freezeRows(_:))))
        table.addItem(item(String(localized: "Fixierung aufheben"), #selector(TableWindowController.unfreeze(_:))))
        table.addItem(.separator())
        table.addItem(item(String(localized: "Spalten ausblenden"), #selector(TableWindowController.hideColumns(_:))))
        table.addItem(item(String(localized: "Alle Spalten einblenden"), #selector(TableWindowController.showAllColumns(_:))))
        table.addItem(.separator())
        table.addItem(item(String(localized: "Spalte teilen …"), #selector(TableWindowController.splitSelectedColumn(_:))))
        table.addItem(item(String(localized: "Spalten verbinden …"), #selector(TableWindowController.joinSelectedColumns(_:))))

        let scripts = submenu(of: menu, title: String(localized: "Skripte"))
        scripts.delegate = UserScriptsMenu.shared

        let window = submenu(of: menu, title: String(localized: "Fenster"))
        window.addItem(item(String(localized: "Im Dock ablegen"), #selector(NSWindow.performMiniaturize(_:)), "m"))
        window.addItem(item(String(localized: "Zoomen"), #selector(NSWindow.performZoom(_:))))
        window.addItem(.separator())
        window.addItem(item(String(localized: "Alle nach vorne bringen"), #selector(NSApplication.arrangeInFront(_:))))
        NSApp.windowsMenu = window

        // AppKit adds the search field at the top.
        let help = submenu(of: menu, title: String(localized: "Hilfe"))
        help.addItem(item(String(localized: "\(name)-Hilfe"), #selector(AppDelegate.openHelp(_:)), "?"))
        help.addItem(item(String(localized: "\(name)-Handbuch"), #selector(AppDelegate.openManual(_:))))
        help.addItem(item(String(localized: "\(name) im Web"), #selector(AppDelegate.openProductPage(_:))))
        help.addItem(.separator())
        help.addItem(item(String(localized: "\(name) auf GitHub"), #selector(AppDelegate.openSourceCode(_:))))
        help.addItem(item(String(localized: "Fehler melden oder Idee vorschlagen …"), #selector(AppDelegate.sendFeedback(_:))))
        help.addItem(.separator())
        help.addItem(item(String(localized: "\(name) unterstützen …"), #selector(AppDelegate.showSupport(_:))))
        NSApp.helpMenu = help

        return menu
    }

    private static func submenu(of menu: NSMenu, title: String) -> NSMenu {
        let entry = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        let submenu = NSMenu(title: title)
        entry.submenu = submenu
        menu.addItem(entry)
        return submenu
    }

    private static func item(_ title: String, _ action: Selector, _ key: String = "",
                             _ modifiers: NSEvent.ModifierFlags = .command) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        if !key.isEmpty { item.keyEquivalentModifierMask = modifiers }
        return item
    }
}
