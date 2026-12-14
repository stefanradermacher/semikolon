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

    var rowHeight: CGFloat { self == .standard ? 24 : 19 }
    /// Space left and right of the text in a cell.
    var padding: CGFloat { self == .standard ? 7 : 4 }
    /// What a column fitted to its content has beyond the width of the text.
    var fitExtra: CGFloat { 2 * padding + 6 }
    var font: NSFont { .systemFont(ofSize: self == .standard ? 13 : 12) }
    var headerFont: NSFont { .boldSystemFont(ofSize: self == .standard ? 13 : 12) }
    var numberFont: NSFont { .monospacedDigitSystemFont(ofSize: self == .standard ? 12 : 11, weight: .regular) }
}
