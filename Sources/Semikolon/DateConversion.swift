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

/// Dates written in one way, written in another: 31.12.2026 as 2026-12-31 and so on.
enum DateConversion {
    struct Parts: Equatable {
        var year, month, day: Int
        var hour = 0, minute = 0, second = 0
        var hasTime = false
        var hasSeconds = false
    }

    /// Which comes first where the order is not given by the separator: 12/31/2026 or 31/12/2026.
    enum Order: Int { case automatic, dayFirst, monthFirst }

    private static func daysIn(month: Int, year: Int) -> Int {
        switch month {
        case 2: return (year % 4 == 0 && year % 100 != 0) || year % 400 == 0 ? 29 : 28
        case 4, 6, 9, 11: return 30
        default: return 31
        }
    }

    /// The parts of a date, with or without a time; nil if the text is no date (or not one that is certain:
    /// a time zone or letters after the time make it nil, so that nothing is lost).
    /// Read are 2026-12-31, 2026/12/31, 31.12.2026, 31.12.26, 31-12-2026, 12/31/2026, and times like 14:05 or 14:05:09.
    static func parse(_ text: String, order: Order = .automatic) -> Parts? {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        let pieces = trimmed.split(whereSeparator: { $0 == " " || $0 == "T" })
        guard let day = pieces.first, pieces.count <= 2 else { return nil }
        func numbers(_ separator: Character) -> [Int]? {
            let parts = day.split(separator: separator, omittingEmptySubsequences: false)
            guard parts.count == 3, parts.allSatisfy({ !$0.isEmpty && $0.count <= 4 && $0.allSatisfy(\.isASCII) && $0.allSatisfy(\.isNumber) }) else { return nil }
            return parts.compactMap { Int($0) }
        }
        func year(_ value: Int, digits: Int) -> Int { digits <= 2 ? value + (value < 70 ? 2000 : 1900) : value }
        var result: Parts?
        for separator: Character in ["-", "/", "."] {
            guard let values = numbers(separator) else { continue }
            let widths = day.split(separator: separator).map(\.count)
            if widths[0] == 4 {
                result = Parts(year: values[0], month: values[1], day: values[2])
            } else if widths[2] == 4 || widths[2] == 2 {
                let monthFirst: Bool
                switch order {
                case .dayFirst: monthFirst = false
                case .monthFirst: monthFirst = true
                case .automatic: monthFirst = separator == "/"
                }
                let y = year(values[2], digits: widths[2])
                result = monthFirst ? Parts(year: y, month: values[0], day: values[1]) : Parts(year: y, month: values[1], day: values[0])
            }
            break
        }
        guard var parts = result, (1...12).contains(parts.month), parts.year >= 1,
              (1...daysIn(month: parts.month, year: parts.year)).contains(parts.day) else { return nil }
        if pieces.count == 2 {
            let time = pieces[1].split(separator: ":", omittingEmptySubsequences: false)
            guard (2...3).contains(time.count), time.allSatisfy({ !$0.isEmpty && $0.count <= 2 && $0.allSatisfy(\.isASCII) && $0.allSatisfy(\.isNumber) }) else { return nil }
            let values = time.compactMap { Int($0) }
            guard values[0] < 24, values[1] < 60, values.count < 3 || values[2] < 60 else { return nil }
            parts.hour = values[0]
            parts.minute = values[1]
            parts.second = values.count == 3 ? values[2] : 0
            parts.hasTime = true
            parts.hasSeconds = values.count == 3
        }
        return parts
    }

    /// The patterns offered for the result (Unicode date format patterns); a time goes after the date.
    enum Preset: Int, CaseIterable {
        case iso, german, american, british, long

        var pattern: String {
            switch self {
            case .iso: return "yyyy-MM-dd"
            case .german: return "dd.MM.yyyy"
            case .american: return "MM/dd/yyyy"
            case .british: return "dd/MM/yyyy"
            case .long: return "d. MMMM yyyy"
            }
        }

        var example: String { self == .long ? String(localized: "31. Dezember 2026") : format(Parts(year: 2026, month: 12, day: 31), pattern: pattern, keepTime: false, preset: self) }

        var title: String {
            switch self {
            case .iso: return String(localized: "Jahr-Monat-Tag (ISO 8601)")
            case .german: return String(localized: "Tag.Monat.Jahr (deutsch)")
            case .american: return String(localized: "Monat/Tag/Jahr (amerikanisch)")
            case .british: return String(localized: "Tag/Monat/Jahr (britisch)")
            case .long: return String(localized: "Ausgeschrieben")
            }
        }
    }

    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    /// The parts written by a pattern; with `keepTime` a time that the date had follows a preset's date,
    /// with the seconds if it had them.
    static func format(_ parts: Parts, pattern: String, keepTime: Bool, preset: Preset?) -> String {
        var pattern = pattern
        if keepTime, parts.hasTime, preset != nil {
            let time = parts.hasSeconds ? "HH:mm:ss" : "HH:mm"
            pattern += preset == .iso ? "'T'" + time : " " + time
        }
        let formatter = self.formatter(for: pattern)
        var components = DateComponents()
        components.year = parts.year
        components.month = parts.month
        components.day = parts.day
        components.hour = parts.hour
        components.minute = parts.minute
        components.second = parts.second
        guard let date = calendar.date(from: components) else { return "" }
        lock.lock()
        defer { lock.unlock() }
        return formatter.string(from: date)
    }

    private static let lock = NSLock()
    private static var formatters: [String: DateFormatter] = [:]

    /// A formatter is slow to make, so each pattern gets one.
    private static func formatter(for pattern: String) -> DateFormatter {
        lock.lock()
        defer { lock.unlock() }
        if let known = formatters[pattern] { return known }
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale.current
        formatter.dateFormat = pattern
        formatters[pattern] = formatter
        return formatter
    }

    /// What a text becomes, or nil if it is no date (then it stays).
    static func convert(_ text: String, order: Order, pattern: String, keepTime: Bool, preset: Preset?) -> String? {
        guard let parts = parse(text, order: order) else { return nil }
        let result = format(parts, pattern: pattern, keepTime: keepTime, preset: preset)
        return result.isEmpty ? nil : result
    }
}
