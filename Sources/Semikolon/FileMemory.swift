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

import Foundation

/// How a file was last looked at. A matter of display, so it is kept by the app, not in the file.
struct FileView: Codable, Equatable {
    var widths: [Double] = []
    /// The measure of the font the widths belong to, to scale them for another one.
    var sample: Double = 0
    var hidden: [Int] = []
    var frozenColumns = 0
    var frozenRows = 0
    /// Chosen in the View menu; nil follows the preference.
    var style: String?
    var labels: String?
    var used = Date()
}

/// Remembers the views of the files last used, by path.
enum FileMemory {
    private static let key = "FileViews"
    private static let limit = 300

    private static var all: [String: Data] { UserDefaults.standard.dictionary(forKey: key) as? [String: Data] ?? [:] }

    private static let formatKey = "FileFormats"

    /// What was chosen to read a file with.
    static func format(of url: URL) -> FileFormat? {
        (UserDefaults.standard.dictionary(forKey: formatKey)?[url.path] as? Data)
            .flatMap { try? JSONDecoder().decode(FileFormat.self, from: $0) }
    }

    static func remember(_ format: FileFormat?, of url: URL) {
        var formats = UserDefaults.standard.dictionary(forKey: formatKey) as? [String: Data] ?? [:]
        formats[url.path] = format.flatMap { try? JSONEncoder().encode($0) }
        UserDefaults.standard.set(formats, forKey: formatKey)
    }

    private static let aliasKey = "TableAliases"

    /// The short name a table goes by in SQL, if the file was given one.
    static func alias(of url: URL) -> String? {
        (UserDefaults.standard.dictionary(forKey: aliasKey) as? [String: String])?[url.path]
    }

    static func setAlias(_ alias: String?, of url: URL) {
        var aliases = UserDefaults.standard.dictionary(forKey: aliasKey) as? [String: String] ?? [:]
        aliases[url.path] = alias?.isEmpty == false ? alias : nil
        UserDefaults.standard.set(aliases, forKey: aliasKey)
    }

    static func view(of url: URL) -> FileView? {
        all[url.path].flatMap { try? JSONDecoder().decode(FileView.self, from: $0) }
    }

    static func remember(_ view: FileView, of url: URL) {
        var views = all
        views[url.path] = try? JSONEncoder().encode(view)
        if views.count > limit {
            // The ones not used for the longest time go.
            let used = views.mapValues { (try? JSONDecoder().decode(FileView.self, from: $0))?.used ?? .distantPast }
            for path in used.sorted(by: { $0.value < $1.value }).prefix(views.count - limit) { views[path.key] = nil }
        }
        UserDefaults.standard.set(views, forKey: key)
    }
}
