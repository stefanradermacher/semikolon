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

/// How closely the grid is set. The preference applies to every window whose style was not chosen
/// in its View menu.
enum TableStyle: String {
    case standard, compact

    private static let key = "TableStyle"
    static let preferenceDidChange = Notification.Name("TableStylePreferenceDidChange")

    static var preferred: TableStyle {
        get { TableStyle(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .standard }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: key)
            NotificationCenter.default.post(name: preferenceDidChange, object: nil)
        }
    }

    /// The font family chosen for the cells; nil is the system font.
    static var preferredFamily: String? {
        get { UserDefaults.standard.string(forKey: fontKey) }
        set {
            UserDefaults.standard.set(newValue, forKey: fontKey)
            NotificationCenter.default.post(name: preferenceDidChange, object: nil)
        }
    }

    private static let fontKey = "TableFont"

    /// The text size chosen for the cells; nil follows the style.
    static var preferredSize: Int? {
        get {
            let size = UserDefaults.standard.integer(forKey: sizeKey)
            return sizes.contains(size) ? size : nil
        }
        set {
            if let newValue {
                UserDefaults.standard.set(min(max(newValue, sizes.lowerBound), sizes.upperBound), forKey: sizeKey)
            } else {
                UserDefaults.standard.removeObject(forKey: sizeKey)
            }
            NotificationCenter.default.post(name: preferenceDidChange, object: nil)
        }
    }

    static let sizes = 9...24
    private static let sizeKey = "TableTextSize"
    var textSize: Int { self == .standard ? 13 : 12 }

    /// Whether every other row has a tinted background.
    static var shadesRows: Bool {
        get { UserDefaults.standard.bool(forKey: shadeKey) }
        set {
            UserDefaults.standard.set(newValue, forKey: shadeKey)
            NotificationCenter.default.post(name: preferenceDidChange, object: nil)
        }
    }

    private static let shadeKey = "ShadeRows"

    /// Whether cells that differ from the file are marked. On unless it was switched off.
    static var highlightsChanges: Bool {
        get { UserDefaults.standard.object(forKey: highlightKey) as? Bool ?? true }
        set {
            UserDefaults.standard.set(newValue, forKey: highlightKey)
            NotificationCenter.default.post(name: preferenceDidChange, object: nil)
        }
    }

    private static let highlightKey = "HighlightChanges"

    /// Whether the row of the current cell is tinted. Off unless it was switched on.
    static var highlightsRow: Bool {
        get { UserDefaults.standard.bool(forKey: "HighlightRow") }
        set {
            UserDefaults.standard.set(newValue, forKey: "HighlightRow")
            NotificationCenter.default.post(name: preferenceDidChange, object: nil)
        }
    }

    /// Whether the column of the current cell is tinted. Off unless it was switched on.
    static var highlightsColumn: Bool {
        get { UserDefaults.standard.bool(forKey: "HighlightColumn") }
        set {
            UserDefaults.standard.set(newValue, forKey: "HighlightColumn")
            NotificationCenter.default.post(name: preferenceDidChange, object: nil)
        }
    }
}

/// How the columns are numbered above the grid: from 0, or with letters as in a spreadsheet.
/// The preference applies to every window where nothing else was chosen in the View menu.
enum ColumnLabels: String {
    case numbers, letters

    private static let key = "ColumnLabels"

    static var preferred: ColumnLabels {
        get { ColumnLabels(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .numbers }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: key)
            NotificationCenter.default.post(name: TableStyle.preferenceDidChange, object: nil)
        }
    }

    func title(of column: Int) -> String {
        self == .numbers ? String(column) : CSV.columnName(column)
    }
}

/// Whether the scroll bars of the table stay in sight or behave as macOS is set to.
enum ScrollBars: String {
    case always, system

    private static let key = "ScrollBars"

    static var preferred: ScrollBars {
        get { ScrollBars(rawValue: UserDefaults.standard.string(forKey: key) ?? "") ?? .always }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: key)
            NotificationCenter.default.post(name: TableStyle.preferenceDidChange, object: nil)
        }
    }

    var scrollerStyle: NSScroller.Style { self == .always ? .legacy : NSScroller.preferredScrollerStyle }
}

/// What the grid is drawn with: a style in a font family. The fonts are made once, not per cell.
struct TableLook: Equatable {
    let style: TableStyle
    let family: String?
    let font: NSFont
    let headerFont: NSFont
    let numberFont: NSFont
    let rowHeight: CGFloat
    let textSize: Int

    init(style: TableStyle, family: String?, textSize chosenSize: Int? = nil) {
        self.style = style
        textSize = chosenSize ?? style.textSize
        let size = CGFloat(textSize)
        func member(bold: Bool, size: CGFloat) -> NSFont? {
            family.flatMap { NSFontManager.shared.font(withFamily: $0, traits: bold ? .boldFontMask : [],
                                                       weight: bold ? 9 : 5, size: size) }
        }
        let chosen = member(bold: false, size: size)
        self.family = chosen == nil ? nil : family
        font = chosen ?? .systemFont(ofSize: size)
        headerFont = member(bold: true, size: size) ?? .boldSystemFont(ofSize: size)
        numberFont = member(bold: false, size: size - 1) ?? .monospacedDigitSystemFont(ofSize: size - 1, weight: .regular)
        // Some families are taller than the system font; their lines must still fit.
        // Rows grow and shrink with the type.
        let usual: CGFloat = style == .standard ? 24 : 19
        rowHeight = max(round(usual * size / CGFloat(style.textSize)), ceil(font.ascender - font.descender) + 4)
    }

    /// Space left and right of the text in a cell.
    var padding: CGFloat { style == .standard ? 7 : 4 }
    /// What a column fitted to its content has beyond the width of the text.
    var fitExtra: CGFloat { 2 * padding + 6 }

    /// How wide a typical piece of text comes out, for scaling column widths from one look to another.
    var sampleWidth: CGFloat {
        ("Name 0123456789 charsheet.level" as NSString).size(withAttributes: [.font: font]).width
    }

    static func == (first: TableLook, second: TableLook) -> Bool {
        first.style == second.style && first.family == second.family && first.textSize == second.textSize
    }
}
