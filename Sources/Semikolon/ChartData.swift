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

/// The points of a chart, worked out from the rows of a table.
enum ChartData {
    enum Kind: Int, CaseIterable { case column, bar, line, area, pie, scatter }
    enum Order: Int, CaseIterable { case byLabel, byValue, asInTable }

    struct Setup {
        var kind = Kind.column
        var label = 0
        /// The columns the figures come from; none counts the rows.
        var values: [Int] = []
        var series: Int?
        var function = Pivot.Function.sum
        /// Show only this many of the largest, the rest as “Sonstige”; 0 shows all.
        var top = 0
        var order = Order.byLabel
    }

    struct Point: Identifiable {
        let id: Int
        let label: String
        /// For a time axis, and for the numbers of a scatter plot.
        let date: Date?
        let number: Double?
        let series: String
        let value: Double
    }

    struct Content {
        var points: [Point] = []
        var seriesNames: [String] = []
        var labelIsDate = false
        var note: String?
        var labelTitle = "", valueTitle = ""
    }

    static let categoryLimit = 200
    static let seriesLimit = 12
    static let scatterLimit = 20_000

    static var otherTitle: String { String(localized: "Sonstige") }

    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }()

    static func date(_ parts: DateConversion.Parts) -> Date? {
        calendar.date(from: DateComponents(year: parts.year, month: parts.month, day: parts.day,
                                           hour: parts.hour, minute: parts.minute, second: parts.second))
    }

    static func build(records: [[String]], names: [String], setup: Setup) -> Content {
        func cell(_ record: [String], _ column: Int) -> String { column < record.count ? record[column] : "" }
        var content = Content()
        content.labelTitle = setup.label < names.count ? names[setup.label] : ""
        let function = setup.values.isEmpty ? Pivot.Function.count : setup.function
        content.valueTitle = setup.values.isEmpty ? Pivot.Function.count.title
            : setup.values.count == 1 ? "\(function.title) – \(names[setup.values[0]])" : function.title
        var decimalComma = false
        if let first = setup.values.first {
            decimalComma = CellValue.usesDecimalComma(records.lazy.map { cell($0, first) }.filter { !$0.isEmpty }.prefix(2000))
        }
        func number(_ text: String) -> Double? { text.isEmpty ? nil : CellValue.number(text, decimalComma: decimalComma) }

        // One series for each value column, or for each value of the series column.
        let byColumns = setup.values.count > 1
        let seriesColumn = byColumns ? nil : setup.series
        var seriesNames: [String] = byColumns ? setup.values.map { names[$0] } : []
        var seriesSeen = Set(seriesNames)
        func seriesName(_ record: [String]) -> String {
            guard let column = seriesColumn else { return setup.values.first.map { names[$0] } ?? content.valueTitle }
            let value = cell(record, column)
            return value.isEmpty ? Pivot.emptyTitle : value
        }

        if setup.kind == .scatter {
            guard let valueColumn = setup.values.first else {
                content.note = String(localized: "Für eine Streuung braucht es eine Spalte mit Zahlen als Werte.")
                return content
            }
            let xComma = CellValue.usesDecimalComma(records.lazy.map { cell($0, setup.label) }.filter { !$0.isEmpty }.prefix(2000))
            var points: [Point] = []
            for record in records {
                guard let x = CellValue.number(cell(record, setup.label), decimalComma: xComma),
                      let y = number(cell(record, valueColumn)) else { continue }
                let name = seriesName(record)
                if seriesSeen.insert(name).inserted { seriesNames.append(name) }
                points.append(Point(id: points.count, label: "", date: nil, number: x, series: name, value: y))
            }
            if points.count > scatterLimit {
                let step = (points.count + scatterLimit - 1) / scatterLimit
                content.note = String(localized: "Von \(points.count) Punkten sind \(points.count / step) gezeigt.")
                points = points.enumerated().filter { $0.offset % step == 0 }.map {
                    Point(id: $0.offset, label: "", date: nil, number: $0.element.number, series: $0.element.series, value: $0.element.value)
                }
            }
            if seriesNames.count > seriesLimit {
                content.note = String(localized: "Mehr als \(seriesLimit) Reihen; gezeigt sind die ersten.")
                let keep = Set(seriesNames.prefix(seriesLimit))
                points = points.filter { keep.contains($0.series) }
                seriesNames = Array(seriesNames.prefix(seriesLimit))
            }
            content.points = points
            content.seriesNames = seriesNames
            if points.isEmpty { content.note = String(localized: "Keine Zahlenpaare gefunden. Beschriftung und Werte müssen Spalten mit Zahlen sein.") }
            return content
        }

        // Group: one figure for each label and series, labels in the order they first appear.
        var labels: [String] = []
        var accumulators: [String: [String: Pivot.Accumulator]] = [:]
        let keepList = function == .median
        for record in records {
            var label = cell(record, setup.label)
            if label.isEmpty { label = Pivot.emptyTitle }
            if accumulators[label] == nil { labels.append(label) }
            let columns: [Int?] = setup.values.isEmpty ? [nil] : setup.values.map { $0 }
            for column in columns {
                var value: Double?
                if let column {
                    let text = cell(record, column)
                    if text.isEmpty, function == .count { continue }
                    value = number(text)
                }
                let name = byColumns ? names[column!] : seriesName(record)
                if seriesSeen.insert(name).inserted { seriesNames.append(name) }
                accumulators[label, default: [:]][name, default: Pivot.Accumulator()].add(value, keepList: keepList)
            }
            if accumulators[label] == nil { accumulators[label] = [:] }
        }
        if seriesNames.count > seriesLimit {
            content.note = String(localized: "Mehr als \(seriesLimit) Reihen; gezeigt sind die ersten.")
            seriesNames = Array(seriesNames.prefix(seriesLimit))
        }
        var figures: [String: [String: Double]] = [:]
        for (label, bySeries) in accumulators {
            for name in seriesNames { if let value = bySeries[name]?.number(function) { figures[label, default: [:]][name] = value } }
        }
        labels = labels.filter { figures[$0] != nil }

        // The labels as dates, as numbers, or as text, in the order the user wants.
        let dates = labels.map { DateConversion.parse($0).flatMap(date) }
        let isDate = !labels.isEmpty && dates.allSatisfy { $0 != nil }
        let dateOf = Dictionary(uniqueKeysWithValues: zip(labels, dates))
        content.labelIsDate = isDate
        let totals = Dictionary(uniqueKeysWithValues: labels.map { ($0, figures[$0]!.values.reduce(0, +)) })
        func byLabel(_ list: [String]) -> [String] {
            if isDate { return list.sorted { dateOf[$0]!! < dateOf[$1]!! } }
            let order = CellValue.order(of: list, ascending: true)
            return order.map { list[$0] }
        }
        var chosen = labels
        var rest: [String] = []
        if labels.count > categoryLimit && setup.top == 0 {
            content.note = String(localized: "\(labels.count) verschiedene Werte sind zu viele für ein Diagramm. Wähle „Größte“, um nur die größten zu zeigen.")
            return content
        }
        if setup.top > 0, labels.count > setup.top {
            let largest = labels.sorted { totals[$0]! > totals[$1]! }
            chosen = Array(largest.prefix(setup.top))
            rest = Array(largest.dropFirst(setup.top))
        }
        switch setup.order {
        case .byLabel: chosen = byLabel(chosen)
        case .byValue: chosen.sort { totals[$0]! > totals[$1]! }
        case .asInTable:
            let position = Dictionary(uniqueKeysWithValues: labels.enumerated().map { ($1, $0) })
            chosen.sort { position[$0]! < position[$1]! }
        }
        var points: [Point] = []
        for label in chosen {
            for name in seriesNames {
                guard let value = figures[label]?[name] else { continue }
                points.append(Point(id: points.count, label: label, date: dateOf[label] ?? nil, number: nil, series: name, value: value))
            }
        }
        if !rest.isEmpty {
            if function == .sum || function == .count {
                for name in seriesNames {
                    let sum = rest.compactMap { figures[$0]?[name] }.reduce(0, +)
                    if sum != 0 { points.append(Point(id: points.count, label: otherTitle, date: nil, number: nil, series: name, value: sum)) }
                }
            } else {
                content.note = String(localized: "\(rest.count) weitere Werte sind nicht gezeigt.")
            }
        }
        if setup.kind == .pie {
            let first = seriesNames.first
            let positive = points.filter { $0.series == first && $0.value > 0 }
            if positive.count < points.filter({ $0.series == first }).count {
                content.note = String(localized: "Negative Werte und Nullen fehlen im Kreisdiagramm.")
            }
            points = positive
            seriesNames = first.map { [$0] } ?? []
        }
        content.points = points
        content.seriesNames = seriesNames
        if points.isEmpty, content.note == nil { content.note = String(localized: "Keine Daten für dieses Diagramm.") }
        return content
    }
}
