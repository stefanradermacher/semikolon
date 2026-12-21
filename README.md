<p align="center">
  <img src="Resources/Assets.xcassets/AppIcon.appiconset/icon_128x128@2x.png" alt="Semikolon app icon" width="128">
</p>

<h1 align="center">Semikolon</h1>

<p align="center">A free, open-source CSV and TSV editor for Mac. View, edit, analyze — and your data stays just as it is.</p>

<p align="center">
  <strong>Coming soon to the Mac App Store</strong>
</p>

<p align="center">
  <a href="https://stefanradermacher.com/projects/semikolon">Website</a> ·
  <a href="docs/Semikolon-Manual.pdf">User Manual</a> ·
  <a href="README.de.md">Deutsch</a>
</p>

![An order list with leading zeros kept in the ZIP code and item number columns](docs/screenshots/store/en/1-tabelle.png)

## Overview

A spreadsheet likes to reinterpret data on opening: leading zeros vanish, part numbers turn into dates, and long digit strings into powers of ten. Semikolon shows every cell the way it is in the file, and writes only when you save.

> “Semikolon” [zemiˈkoːlɔn] is the German word for “semicolon”.

## Features

- **The file stays as it is:** delimiter, text encoding and line ending are detected and kept when saving.
- **Large files:** tables with more than a million rows stay usable.
- **Filtering:** several conditions for text, numbers and dates, without changing the file.
- **Find and replace:** with matches marked as you type, including regular expressions.
- **Column tools:** count, minimum, maximum, sum, mean, median, quartiles, standard deviation and all values of a column; “Analyze Columns” gives one row of figures per column.
- **Analysis:** pivot tables, charts (columns, bars, line, area, pie, scatter) as a tab, sum, mean and median of the selection in the status bar.
- **Dates:** convert dates to another format, with a preview.
- **Editing:** insert, move, duplicate, split and join rows and columns, with undo.
- **SQL:** query your tables, also several files at once with JOIN; INSERT, UPDATE and DELETE change the table of the window, marked and undoable.
- **Scripts:** your own scripts in any language (shell, Python, Perl …) transform the selection, columns, or the whole table, with CSV, TSV, or JSON; one undo step.
- **Read Only:** lock a table against accidental changes; remembered per file.
- **Orientation:** the row and the column of the current cell can be highlighted, each on its own (Settings).
- **Problem reports:** uneven rows, misplaced quotation marks and unreadable characters.
- **Split and append:** divide files by row count or column values, and append them again.

![Rows filtered by city](docs/screenshots/store/en/3-filter.png)

![Column tools with statistics and a list of values](docs/screenshots/store/en/4-spalte.png)

![A join over two files in the SQL sidebar, with the result as a new table](docs/screenshots/store/en/6-sql.png)

## Requirements

- macOS 15 or later
- English and German

Semikolon will be free, with all features included. There will be no ads and no subscriptions. The optional in-app purchases are voluntary tips that unlock nothing.

## Privacy

No tracking, no analytics, no data collection. Semikolon itself never connects to the internet; only a voluntary tip goes through the App Store. Your files and settings stay on your Mac. See the [privacy policy](https://stefanradermacher.com/projects/semikolon/datenschutz).

## Documentation and Support

- [User Manual](docs/Semikolon-Manual.pdf), also available in the app under Help
- [Support](https://stefanradermacher.com/projects/semikolon/support)
- [Report a bug or suggest a feature](https://github.com/stefanradermacher/semikolon/issues) (please do not attach confidential data)

## Building from Source

You need Xcode 27 or later. Open `Semikolon.xcodeproj` and press ⌘R, or build from the command line without installing:

```sh
./build.sh --no-install
```

The app is written to `build/Semikolon.app`. Without `--no-install`, the script also installs it in `/Applications`. No developer account is needed. Details are in the [development documentation](docs/development.md) (in German).

The official prebuilt app will be distributed only through the Mac App Store.

## License and Trademarks

The source code is licensed under the [Apache License 2.0](LICENSE). The name “Semikolon”, the app and document icons and the script that draws them are not part of the licensed work; see [TRADEMARKS.md](TRADEMARKS.md) and [NOTICE](NOTICE).

---

**[SR Projects](https://stefanradermacher.com/projects/)** · Small, fast tools. No tracking. No ads. No nonsense.

Also from SR Projects: [Leser](https://github.com/stefanradermacher/leser), a PDF reader, and [Motiv](https://github.com/stefanradermacher/motiv), an image viewer for Mac.
