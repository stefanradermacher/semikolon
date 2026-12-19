<!--
Texts of the manual; `swift scripts/make_manual.swift en` makes the PDF from them.
The format is described at the top of de.md.
-->

Dokumenttitel: Semikolon – Manual
Thema: CSV editor for macOS
Untertitel: Manual of the CSV editor for macOS
Leitsatz: Your data, just as it is.
Einleitung: Open, search, filter, and edit tables made of text, without your data being reinterpreted.
Free, without ads, and without data collection.

# About This Manual

Semikolon is an editor for CSV files and related formats. A spreadsheet likes to reinterpret data on opening: leading zeros vanish, numbers turn into dates, and long digit strings into powers of ten. Semikolon treats every cell as the text that is in the file.

## What Semikolon Is About

- A grid that stays fluid even with more than a million rows
- Find and replace with matches marked as you type, also with regular expressions
- Filtering with several conditions, without changing the file
- Delimiter, encoding, and line ending are detected and kept when saving
- Split, append, print, and copy as Markdown or HTML
- Free and open source under the Apache License 2.0, without ads and without data collection
- German and English

> Semikolon writes a file only when you save it. Fields get quotation marks where they are needed; unnecessary ones from the original are dropped.

# Files and Windows

Open files with “File → Open…” (⌘O), by double-clicking them in the Finder, or by dragging them onto a Semikolon window. Further files appear as tabs in the same window. ⌘N starts a new document. At launch, Semikolon opens only what you open, not the files from last time.

## Which Files

Semikolon reads text files whose columns are separated by commas, semicolons, tabs, or vertical bars, such as `.csv` and `.tsv`. Files with other extensions such as `.txt`, `.tab`, `.psv`, or `.dsv` can be opened, too, and are saved under their own name. Semikolon does not read Excel workbooks.

If a file starts with Excel’s line `sep=;`, Semikolon takes the delimiter from it; the line does not show in the table and is kept when saving.

## Default App

To have a double-click on a CSV or TSV file open Semikolon, choose that in the settings under “Default app”. Semikolon also offers it after a few days of use, at most twice. “Restore” gives both kinds of file back to the apps that had them before. On macOS 15 and early versions of macOS 26, this only works in the Finder: select a file, choose “File → Get Info”, choose Semikolon under “Open with”, and click “Change All…”, once for each format. Settings then describe this way instead of offering the button.

## Read Only

“File → Read Only” locks the table against accidental changes. Cells can then not be edited, rows and columns not inserted, deleted, moved, or sorted, and pasting, replacing, SQL changes, and scripts that would change the table are locked as well. Viewing, searching, filtering, copying, analyses, and saving to a new file stay possible. A lock in the status bar and “– Read Only” in the title show the state. Semikolon remembers the lock for each file, so it is back the next time you open it.

## Open in Text Editor

“File → Open in Text Editor” shows the file as it really is, in the app that opens plain text on your Mac. With unsaved changes, Semikolon first asks whether to save.

## Saving and Outside Changes

Semikolon writes back what it read: rows you do not change stay the same, character for character, with their quotes and line endings, even when you move or sort them. In changed rows, Semikolon puts quotes where they are needed and in columns that had them throughout.

⌘S saves, “Save As…” (⇧⌘S) creates a new file, “Duplicate” a copy, and “Rename…” gives the file another name. If another program changes the open file, Semikolon reloads it. If you have unsaved changes of your own, a bar asks whether to reload or to keep your version.

# The Table

![A list of orders in Semikolon](docs/screenshots/en/1-tabelle.png)

Rows and columns are numbered from 0. The first row counts as the header and stays at the top while scrolling; “Table → First Row as Header” (⇧⌘H) turns that off. Instead of numbers, “View → Column Titles” can show letters as in Excel.

## Selecting

- A click selects a cell, dragging or ⇧-click a rectangle
- A click on a row or column number selects the whole row or column
- ⌘-click on the numbers selects several separate rows or columns
- The status bar shows the size of the table, the extent of the selection, and the length of the cell

## Editing

Just start typing to replace the content of a cell. ↩ or a double-click edits what is there, ↩ and ⇥ move on, Esc discards, and ⌫ empties the selection. While you type, Semikolon suggests values that already occur in the column; you can turn that off in the settings. ⌘Z undoes any change.

Writing into an empty cell outside the data makes the table larger.

## Seeing What Changed

Whatever differs from the file is easy to spot: changed cells have an orange background and a small corner mark, and new rows and columns are blue. Under the window name, Semikolon says how many cells changed and how many rows and columns were added or deleted. Sorting and moving do not count as changes. Once you save, the comparison starts over.

In the context menu of a changed cell, “Restore Original” brings back the content from the file, and “Discard All Changes in This Row” does so for the whole row. “Edit → Discard All Changes” resets the whole table; ⌘Z undoes that too. ⌥⌘G and ⇧⌥⌘G jump to the next and previous change. “View → Highlight Changes” and the settings turn the colors off.

## Copy and Paste

Copy, cut, and paste also work together with Numbers and Excel. A single pasted value fills the whole selection. Which delimiter is used for copying is set in the settings. “Copy as Markdown” and “Copy as HTML” put the selection on the clipboard as a finished table; such tables can be pasted again, too.

# Rows and Columns

The commands are in the “Table” menu and in the context menu of the row and column numbers. As many rows or columns are inserted as are selected. Selected rows and columns can also be dragged by their header to another place.

## Width, Freezing, Hiding

Change the width of a column at the line next to its number; a double-click fits it to the content. “Freeze up to Here” keeps columns or rows in place while scrolling. “Hide Columns” takes columns out of the view; the file keeps them.

## Splitting and Joining

“Split Column…” breaks a column into several at a delimiter, and “Join Columns…” puts the selected ones together.

## A View per File

For every file, Semikolon remembers column widths, hidden and frozen columns and rows, style, and column titles. The file itself is not touched.

# Find and Replace

![Matches are marked as you type](docs/screenshots/en/2-suchen.png)

⌘F opens the search, ⌥⌘F adds replacing. Matches are marked while you type. On request, the search matches case, requires the whole cell, understands regular expressions, or keeps to the selected columns. ⌘G and ⇧⌘G go to the next and previous match. Before “Replace All”, the bar shows how many matches there are and what becomes of them.

# Sorting and Filtering

## Sorting

A double-click on the column number sorts by that column, another one in the other direction. Numbers, also with a decimal comma, and dates are compared as such. Sorting really rearranges the rows; ⌘Z takes it back.

## Filtering

![Only the rows with the city Bonn](docs/screenshots/en/3-filter.png)

⇧⌘F opens the filter bar. Every condition applies to one column: text, numbers, dates, empty, occurring more than once, or a regular expression. With “is one of”, you enter several values and get suggestions from the column. With several conditions, either all of them or at least one must hold. The file stays unchanged.

## Column Tools

The symbol in the column header opens the tools of the column: sorting, quick facts such as count, empty and distinct values, minimum, maximum, sum, and mean, for numbers also median, quartiles, standard deviation, and variance (as a sample, divided by n − 1) and the most frequent value, and a list of all values to choose from for filtering.

## Analyzing Columns

“Table → Analyze Columns” creates a row for each column and opens them as a new, unsaved table that you can sort, filter, copy, or save. It shows the type (integer, decimal number, date, text, mixed, or empty), how many cells are filled and empty, the distinct values, minimum, maximum, mean, and median for numbers, the shortest and longest length of the values, and notes: text among numbers, values with spaces at the edge, an empty column, only one value, or all values distinct (probably a key). Nothing is reinterpreted: a column of postal codes such as 01067 stays text.

If you select several cells, the status bar shows the sum, mean, and median of the numbers among them.

## Pivot Table

“Table → Pivot Table…” summarizes the table by values and opens the result as a new, unsaved table. In the dialog you choose:

- **Rows** (and optionally “Then by”): the column or two columns whose values make the rows.
- **Columns:** optionally a column whose values become column headers (up to 500 distinct values).
- **Values** and **Function:** the column to calculate from, and sum, mean, minimum, maximum, median, or count. Without a values column the pivot table counts rows. Values that are not numbers and empty cells do not count for the functions; count counts everything that is filled.
- **Totals:** a total column and a total row, each with the same function over all values (so the mean in the total row is the mean of all values, not the mean of the means).

With a filter set, only the rows it shows are evaluated. Rows and columns are sorted as in sorting, numbers as numbers. For anything the dialog cannot do, the SQL sidebar remains.

## Chart

“Table → Chart…” opens a chart as a new tab in the window. It is a snapshot of the table at the time it is opened; if the table changes, the tab says “The table has changed”, and “Refresh” reads it again. You set what is shown in the tab:

- **Kind:** columns, bars, line, area, pie, or scatter.
- **Label** and **Values:** the column for the label and one or more columns of numbers. Several value columns make several series. If the label is a date column, line and area get a time axis. Without a values column the chart counts rows.
- **Series:** a column whose values make the series, such as kind A and kind B.
- **Function:** If a label occurs more than once, it is summarized with sum, mean, minimum, maximum, median, or count, as with the pivot table.
- **Source:** the visible rows of the table or the selected rows.
- **Largest:** only the 5, 10, 20, or 50 largest values, the rest as “Other” (with sum and count; otherwise only a note). Semikolon does not draw more than 200 distinct labels; “Largest” helps then.
- **Order:** by label (dates by date, numbers by number), by value, or as in the table.
- **Title** and **Show values** (on columns and bars).

A scatter plot needs numbers as label (x) and as value (y) and draws each row as a point, up to 20,000. “Save…” writes the chart as PNG or PDF, always on white and at a fixed size; “Copy” puts it on the clipboard as an image.

## Converting Date Formats

“Table → Convert Date Format…” writes the dates among the selected cells in another format, for example 31.12.2026 as 2026-12-31. Select the cells or whole columns, then choose in the dialog how to read and how to write:

- **Read as:** “Automatic” recognizes 31.12.2026, 2026-12-31, and 12/31/2026 (with slashes the month comes first). For values such as 01/02/2026, “Day before month” or “Month before day” says what is meant. Two-digit years below 70 count as 20xx, the others as 19xx.
- **Write as:** ISO 8601, German, American, British, written out (“December 31, 2026”), or a custom pattern of letters such as yyyy, MM, dd, HH, mm, and ss (for example d.M.yy).
- **Time:** If the value had a time, it is kept (with seconds only if there were any), or dropped.

The preview shows some values before and after and how many can be read. Whatever is not a valid date (such as 29.02.2026) stays as it is, and so do values with a time zone, so that nothing is lost. The conversion is one step that ⌘Z takes back.

## Saving Only What Is Visible

“File → Export Visible…” (⇧⌘E) writes the result of filter and hidden columns to a new file.

# SQL Queries

## Asking Questions of the Table

⌥⌘S opens the SQL sidebar on the right (“View → Show SQL Sidebar”). At the top you see the open tables with their columns; double-click a name to put it into the query, with a space where needed, or in a list of columns (after SELECT, GROUP BY, ORDER BY) with a comma and a space. Type the query below it and press ⌘↩ to run it. Keywords, functions, names, strings, numbers, and comments are colored. You can drag the divider between the list and the query. While you type, Semikolon suggests matching names, functions, and keywords (Esc or F5 opens the list by hand); after `table.` only that table’s columns appear. The symbol at the right of the status bar shows and hides the sidebar. Left of “Run”, one symbol clears the query field (⌘Z brings the text back) and the other pastes the clipboard. The result opens as a new, unsaved table that you can sort, filter, or save as CSV. As long as you have not changed it, you can close it without being asked to save; a setting under “General” turns this off.

![A join over two files: the result opens as a new table](docs/screenshots/en/4-sql.png)

Semikolon uses SQLite for this, so you have `count()`, `min()`, `max()`, `sum()`, `avg()`, `GROUP BY`, `HAVING`, `ORDER BY`, `LIMIT`, `JOIN`, and subqueries. `SELECT`, `INSERT`, `UPDATE`, and `DELETE` are possible. `INSERT`, `UPDATE`, and `DELETE` only act on the table of the window in which you run the statement, under its name or as `data`. The result does not open as a new table: the table itself is changed, the changed cells are colored, and ⌘Z undoes the statement in one step (the table has the focus afterwards, so that ⌘Z does not hit the text of the query). A number that did not change keeps the way it was written, so `0,04` does not become `0.04`. If a statement affects more than 1000 rows, Semikolon asks first. The file only changes when you save. SQL sorts text by German rules here: `ORDER BY` puts umlauts next to their letter (“ähnlich” before “Apfel”), but equality stays exact (“Meier” is not “meier”). `COLLATE NOCASE` ignores case, and `COLLATE NATSORT` also ignores case and puts numbers in text in order (x2 before x10). The clock icon next to the paste icon lists the last 50 queries; choosing one puts it in the query field. The row number `rowid` cannot be changed. New rows from `INSERT` go to the end of the table.

## Names

- The table of the window is at the top of the list, under the name of its file (cleaned up) or its alias, and is always also called `data`. Both names are equal and can be used in the same join. Other open files are called like their file or by their alias; that way you can join several files.
- Columns are called like the header, with spaces and special characters turned into `_` (“Item No” becomes `Item_No`). Without a header or with empty names they are called `column1`, `column2`, and so on. `rowid` is the row number.
- To give a table an alias, right-click it in the list (“Set Alias…”). It belongs to the file, also the next time you open it.
- A column counts as numbers when all its values are numbers (also with a decimal comma like `0,04`); empty values are then NULL. Values like `01067` stay text, so no leading zero is lost.

# Scripts

Your own transformations can be written as scripts in any language that runs on the Mac: shell, Perl, Python, Ruby, Swift, or whatever else is installed. They live in the scripts folder, which “Scripts → Open Scripts Folder” shows in the Finder, and appear in the “Scripts” menu. New scripts are there at once. Subfolders become submenus, and a number before the name only sets the order: “01 Sort.sh” is called “Sort” in the menu. “Install Example Scripts…” puts three examples in the folder.

A script gets the table as text on its standard input and returns a table on its standard output. It must be executable (in Terminal: chmod +x) and begin with a line such as #!/bin/zsh. Without further settings it gets the selected cells, and its result replaces exactly those, starting at the top left cell; whatever lies beyond stays as it was. The table grows if the result is larger.

## Input, Output, and Format

Three lines at the start of the script, in its comment syntax, change that:

- @input selection: the selected cells (the default)
- @input rows: the selected rows in full
- @input columns: the selected columns in full, with the header row
- @input table: the whole table, with the header row
- @input visible: the table as it is shown right now, filtered and sorted, with the header row
- @input none: nothing
- @output replace-selection: writes the result from the top left cell of the input on (the default, except with @input table)
- @output replace-table: replaces the whole table, also with another number of rows and columns (the default with @input table)
- @output append-rows: adds the result as new rows at the bottom
- @output insert-column: inserts the result as new columns, row by row to match the input: after the last selected column, or at the end with rows or the whole table
- @output new-table: opens the result as a new table; its first row becomes the header row
- @output copy: puts the result on the clipboard
- @output none: discards the result
- @format csv: lines with the delimiter of the file and quotation marks where they are needed (the default)
- @format tsv: lines with tabs, handy for awk and cut as long as no cell contains a tab or a line break
- @format json: a list of objects whose keys are the column names from the header row, handy for jq, Python, or Node; all values are text. Without a header row it is a list of lists. The script returns the same form (numbers, booleans, and null become text, nested values become JSON again). Columns it adds come after the known ones in alphabetical order, because JSON has no order for them

A script also gets four arguments: the path of the file (empty if it has none), the row and column of the current cell (counted from 1, the header row being row 1), whether there is a header row (1 or 0), and the delimiter. That lets it skip the header row or address a column.

Applying a result is one step (“Script: name”) that ⌘Z takes back; the changed cells are marked, and nothing is saved until you say so. If a script ends with an error, Semikolon shows what it wrote to the error output. If a script runs longer than a second, a window with a “Cancel” button appears; the result is then discarded (the script itself finishes in the background). If a script returns nothing, the table stays as it was. If the table changes while a script is running, the result is not applied but offered as a new table.

> Scripts run outside the sandbox of Semikolon, with your rights; they can do anything a program in Terminal can. Only put scripts in the folder that you trust.

# Format and Large Files

## Delimiter, Encoding, Line Ending

On opening, Semikolon detects how a file is made up and saves it the same way. The status bar shows delimiter, encoding, and line ending; a click on them reads the file differently or sets how it is saved. The same is in the “File” menu under “Reread With” and “Save With”. If accented letters look wrong, another encoding helps.

## Notes on the File

If rows have different numbers of columns, quotation marks are misplaced, or characters cannot be read, a bar above the table names the problem; “Show” jumps to the place.

## Splitting and Appending

“Split File…” spreads the visible rows over several files, by number of rows or by the values of a column, each with the header row if you like. “Append Files…” appends the rows of other files; if they have a header row, the columns are matched by name.

## Large Files

Files with more than a million rows can be edited, too. A bar shows the progress when opening and sorting, and saving runs in the background. Semikolon needs about five times the size of the file in memory for this.

# Printing and Settings

## Printing and PDF

⌘P prints the table with the header row on every page, fitted to the page width if you like. The print dialog can also save it as a PDF.

## Settings

⌘, opens two tabs: “General” with the default app, the delimiter used for copying, and suggestions while typing, and “Appearance” with table style (standard or compact), column titles, font, text size, shading of every other row, highlighting of the row and of the column of the current cell, each on its own (off at first; a faint tint helps to keep your bearings in wide tables), and the behavior of the scroll bars. You can also change the text size directly with ⌘+ and ⌘−; ⌘0 returns to the size of the table style. This applies to all windows.

## Privacy

Semikolon has no tracking, no analytics, and no ads, and makes no internet connections of its own; only a voluntary tip goes through the App Store. Your files and settings stay on your Mac.

# Keyboard Shortcuts

## Files

| New | ⌘N |
| Open | ⌘O |
| Save | ⌘S |
| Save As | ⇧⌘S |
| Export Visible | ⇧⌘E |
| Print | ⌘P |
| Settings | ⌘, |
| Bigger, Smaller, Default Text Size | ⌘+, ⌘−, ⌘0 |

## Editing

| Undo, Redo | ⌘Z, ⇧⌘Z |
| Go to Start, End of Row | Home, End or ⌘←, ⌘→ |
| Go to Start, End of Column | ⌘Home, ⌘End or ⌘↑, ⌘↓ |
| Insert Row Above, Below | ⌥⌘↑, ⌥⌘↓ |
| Insert Column Left, Right | ⌥⌘←, ⌥⌘→ |
| Move Rows or Columns | ⌃⌘ arrows |
| Duplicate | ⌘D |
| Delete Rows | ⌘⌫ |
| Next, Previous Change | ⌥⌘G, ⇧⌥⌘G |
| Show, Hide SQL Sidebar | ⌥⌘S |
| Run SQL Query | ⌘↩ |
| Delete Columns | ⌥⌘⌫ |

## Search and View

| Find | ⌘F |
| Find and Replace | ⌥⌘F |
| Find Next, Previous | ⌘G, ⇧⌘G |
| Filter | ⇧⌘F |
| First Row as Header | ⇧⌘H |
| Help | ⌘? |
