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
import Charts
import SwiftUI

/// What a chart tab shows and how: a snapshot of the rows, and the choices on top of the chart.
@MainActor
final class ChartModel: ObservableObject {
    enum Source: Int { case table, selection }

    let titles: [String]
    @Published var setup: ChartData.Setup
    @Published var source = Source.table
    @Published var title = ""
    @Published var showValues = false
    @Published private(set) var stale = false
    private(set) var tableRecords: [[String]]
    private(set) var selectionRecords: [[String]]
    private var revision: Int
    private let reload: () -> (table: [[String]], selection: [[String]], revision: Int)?
    private let currentRevision: () -> Int?

    init(titles: [String], table: [[String]], selection: [[String]], revision: Int, setup: ChartData.Setup,
         reload: @escaping () -> (table: [[String]], selection: [[String]], revision: Int)?, currentRevision: @escaping () -> Int?) {
        self.titles = titles
        tableRecords = table
        selectionRecords = selection
        self.revision = revision
        self.setup = setup
        self.reload = reload
        self.currentRevision = currentRevision
    }

    var records: [[String]] { source == .selection ? selectionRecords : tableRecords }
    var content: ChartData.Content { ChartData.build(records: records, names: titles, setup: setup) }

    func refresh() {
        guard let fresh = reload() else { return }
        tableRecords = fresh.table
        selectionRecords = fresh.selection
        revision = fresh.revision
        stale = false
        objectWillChange.send()
    }

    func checkStale() { stale = currentRevision().map { $0 != revision } ?? false }
}

/// The chart itself, as it is shown and as it is saved.
struct ChartCanvas: View {
    let content: ChartData.Content
    let setup: ChartData.Setup
    let title: String
    let showValues: Bool

    private var multiple: Bool { content.seriesNames.count > 1 }

    var body: some View {
        VStack(spacing: 12) {
            if !title.isEmpty { Text(title).font(.title2.weight(.semibold)) }
            if content.points.isEmpty {
                Text(content.note ?? "").foregroundStyle(.secondary).frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                chart
                if let note = content.note { Text(note).font(.footnote).foregroundStyle(.secondary) }
            }
        }
        .padding(16)
    }

    private func valueText(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)))
    }

    @ViewBuilder private var chart: some View {
        let label = content.labelTitle, value = content.valueTitle
        Chart(content.points) { point in
            switch setup.kind {
            case .column:
                BarMark(x: .value(label, point.label), y: .value(value, point.value))
                    .foregroundStyle(by: .value(String(localized: "Reihe"), point.series))
                    .position(by: .value(String(localized: "Reihe"), point.series))
                    .annotation(position: .top) { if showValues { Text(valueText(point.value)).font(.caption2) } }
            case .bar:
                BarMark(x: .value(value, point.value), y: .value(label, point.label))
                    .foregroundStyle(by: .value(String(localized: "Reihe"), point.series))
                    .position(by: .value(String(localized: "Reihe"), point.series))
                    .annotation(position: .trailing) { if showValues { Text(valueText(point.value)).font(.caption2) } }
            case .line:
                if content.labelIsDate, let date = point.date {
                    LineMark(x: .value(label, date), y: .value(value, point.value))
                        .foregroundStyle(by: .value(String(localized: "Reihe"), point.series))
                } else {
                    LineMark(x: .value(label, point.label), y: .value(value, point.value))
                        .foregroundStyle(by: .value(String(localized: "Reihe"), point.series))
                }
            case .area:
                if content.labelIsDate, let date = point.date {
                    AreaMark(x: .value(label, date), y: .value(value, point.value))
                        .foregroundStyle(by: .value(String(localized: "Reihe"), point.series))
                } else {
                    AreaMark(x: .value(label, point.label), y: .value(value, point.value))
                        .foregroundStyle(by: .value(String(localized: "Reihe"), point.series))
                }
            case .pie:
                SectorMark(angle: .value(value, point.value), innerRadius: .ratio(0.45), angularInset: 1)
                    .foregroundStyle(by: .value(label, point.label))
            case .scatter:
                PointMark(x: .value(label, point.number ?? 0), y: .value(value, point.value))
                    .foregroundStyle(by: .value(String(localized: "Reihe"), point.series))
            }
        }
        .chartLegend(multiple || setup.kind == .pie ? .visible : .hidden)
        .chartYAxis { AxisMarks(position: .leading) }
        .chartXAxisLabel(setup.kind == .bar ? value : label)
        .chartYAxisLabel(setup.kind == .bar ? label : value)
    }
}

/// The tab: choices on top, chart below, and the buttons to save or copy it.
struct ChartTabView: View {
    @ObservedObject var model: ChartModel
    let save: (ChartModel) -> Void
    let copy: (ChartModel) -> Void

    private func isOn(_ column: Int) -> Binding<Bool> {
        Binding(get: { model.setup.values.contains(column) },
                set: { on in
                    if on { model.setup.values.append(column) } else { model.setup.values.removeAll { $0 == column } }
                    model.setup.values.sort()
                })
    }

    private var valuesTitle: String {
        model.setup.values.isEmpty ? String(localized: "(Zeilen zählen)") : model.setup.values.map { model.titles[$0] }.joined(separator: ", ")
    }

    private func kindName(_ kind: ChartData.Kind) -> String {
        switch kind {
        case .column: return String(localized: "Säulen")
        case .bar: return String(localized: "Balken")
        case .line: return String(localized: "Linie")
        case .area: return String(localized: "Fläche")
        case .pie: return String(localized: "Kreis")
        case .scatter: return String(localized: "Streuung")
        }
    }

    var body: some View {
        let content = model.content
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Picker("", selection: $model.setup.kind) {
                        ForEach(ChartData.Kind.allCases, id: \.self) { Text(kindName($0)).tag($0) }
                    }
                    .pickerStyle(.segmented).labelsHidden().frame(maxWidth: 420)
                    TextField(String(localized: "Titel"), text: $model.title).textFieldStyle(.roundedBorder).frame(maxWidth: 220)
                    Spacer()
                    if model.stale {
                        Text(String(localized: "Die Tabelle hat sich geändert.")).font(.footnote).foregroundStyle(.orange)
                    }
                    Button(String(localized: "Aktualisieren")) { model.refresh() }
                    Button(String(localized: "Sichern …")) { save(model) }
                    Button(String(localized: "Kopieren")) { copy(model) }
                }
                HStack(spacing: 14) {
                    Picker(model.setup.kind == .scatter ? String(localized: "X:") : String(localized: "Beschriftung:"), selection: $model.setup.label) {
                        ForEach(model.titles.indices, id: \.self) { Text(model.titles[$0]).tag($0) }
                    }.fixedSize()
                    Menu {
                        ForEach(model.titles.indices, id: \.self) { column in
                            Toggle(model.titles[column], isOn: isOn(column))
                        }
                    } label: { Text(String(localized: "Werte: \(valuesTitle)")) }.fixedSize()
                    Picker(String(localized: "Reihen:"), selection: Binding(get: { model.setup.series ?? -1 }, set: { model.setup.series = $0 < 0 ? nil : $0 })) {
                        Text(String(localized: "(keine)")).tag(-1)
                        ForEach(model.titles.indices, id: \.self) { Text(model.titles[$0]).tag($0) }
                    }.fixedSize().disabled(model.setup.values.count > 1)
                    Picker(String(localized: "Rechenart:"), selection: $model.setup.function) {
                        ForEach(Pivot.Function.allCases, id: \.self) { Text($0.title).tag($0) }
                    }.fixedSize().disabled(model.setup.values.isEmpty || model.setup.kind == .scatter)
                }
                HStack(spacing: 14) {
                    Picker(String(localized: "Quelle:"), selection: $model.source) {
                        Text(String(localized: "Tabelle")).tag(ChartModel.Source.table)
                        Text(String(localized: "Auswahl")).tag(ChartModel.Source.selection)
                    }.fixedSize()
                    Picker(String(localized: "Größte:"), selection: $model.setup.top) {
                        Text(String(localized: "alle")).tag(0)
                        ForEach([5, 10, 20, 50], id: \.self) { Text("\($0)").tag($0) }
                    }.fixedSize().disabled(model.setup.kind == .scatter)
                    Picker(String(localized: "Reihenfolge:"), selection: $model.setup.order) {
                        Text(String(localized: "nach Beschriftung")).tag(ChartData.Order.byLabel)
                        Text(String(localized: "nach Wert")).tag(ChartData.Order.byValue)
                        Text(String(localized: "wie in der Tabelle")).tag(ChartData.Order.asInTable)
                    }.fixedSize().disabled(model.setup.kind == .scatter)
                    Toggle(String(localized: "Werte zeigen"), isOn: $model.showValues)
                        .disabled(model.setup.kind != .column && model.setup.kind != .bar)
                }
            }
            .padding(12)
            Divider()
            ChartCanvas(content: content, setup: model.setup, title: model.title, showValues: model.showValues)
        }
    }
}

/// The window of a chart tab; it keeps itself until the tab is closed.
@MainActor
final class ChartTabController: NSObject, NSWindowDelegate {
    private static var open: [ChartTabController] = []
    private let window: NSWindow
    private let model: ChartModel

    /// Opens a chart as a tab of `host`.
    static func show(model: ChartModel, name: String, next host: NSWindow) {
        let controller = ChartTabController(model: model, name: name)
        open.append(controller)
        host.addTabbedWindow(controller.window, ordered: .above)
        controller.window.makeKeyAndOrderFront(nil)
    }

    private init(model: ChartModel, name: String) {
        self.model = model
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1000, height: 640),
                          styleMask: [.titled, .closable, .miniaturizable, .resizable], backing: .buffered, defer: true)
        super.init()
        window.isReleasedWhenClosed = false
        window.isRestorable = false
        window.tabbingMode = .preferred
        window.tabbingIdentifier = "table"
        window.title = name
        window.minSize = NSSize(width: 640, height: 420)
        window.delegate = self
        window.contentViewController = NSHostingController(rootView: ChartTabView(
            model: model, save: { [weak self] in self?.save($0) }, copy: { [weak self] in self?.copy($0) }))
    }

    func windowDidBecomeKey(_ notification: Notification) { model.checkStale() }

    func windowWillClose(_ notification: Notification) {
        Self.open.removeAll { $0 === self }
    }

    /// The chart as saved: on white, whatever the appearance of the screen, at a fixed size.
    private func exportView(_ model: ChartModel) -> some View {
        ChartCanvas(content: model.content, setup: model.setup, title: model.title, showValues: model.showValues)
            .frame(width: 1000, height: 640)
            .background(Color.white)
            .environment(\.colorScheme, .light)
    }

    private func png(_ model: ChartModel) -> Data? {
        let renderer = ImageRenderer(content: exportView(model))
        renderer.scale = 2
        guard let image = renderer.cgImage else { return nil }
        return NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    }

    private func pdf(_ model: ChartModel) -> Data? {
        let renderer = ImageRenderer(content: exportView(model))
        let data = NSMutableData()
        guard let consumer = CGDataConsumer(data: data as CFMutableData) else { return nil }
        var box = CGRect(x: 0, y: 0, width: 1000, height: 640)
        guard let context = CGContext(consumer: consumer, mediaBox: &box, nil) else { return nil }
        renderer.render { _, draw in
            context.beginPDFPage(nil)
            draw(context)
            context.endPDFPage()
        }
        context.closePDF()
        return data as Data
    }

    private func copy(_ model: ChartModel) {
        guard let data = png(model) else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setData(data, forType: .png)
    }

    private func save(_ model: ChartModel) {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png, .pdf]
        panel.nameFieldStringValue = (model.title.isEmpty ? window.title : model.title) + ".png"
        panel.beginSheetModal(for: window) { [weak self] response in
            guard response == .OK, let url = panel.url, let self else { return }
            let data = url.pathExtension.lowercased() == "pdf" ? self.pdf(model) : self.png(model)
            do {
                guard let data else { throw CocoaError(.fileWriteUnknown) }
                try data.write(to: url)
            } catch {
                NSAlert(error: error).beginSheetModal(for: self.window)
            }
        }
    }
}

extension TableWindowController {
    /// Whether a column holds only numbers, judged by its first rows.
    private func isNumeric(_ column: Int, in records: [[String]]) -> Bool {
        let sample = records.prefix(1000).map { column < $0.count ? $0[column] : "" }.filter { !$0.isEmpty }
        guard !sample.isEmpty else { return false }
        let comma = CellValue.usesDecimalComma(sample)
        return sample.allSatisfy { CellValue.number($0, decimalComma: comma) != nil && !$0.hasPrefix("0") || $0 == "0" }
    }

    /// A chart of the table as a new tab; what to show is chosen in the tab.
    @objc func showChart(_ sender: Any?) {
        guard let window, let sheet, let document = csvDocument else { return }
        sheet.commitEditing()
        func snapshot() -> (table: [[String]], selection: [[String]], revision: Int)? {
            guard let sheet = self.sheet, let document = self.csvDocument else { return nil }
            let table = (0..<sheet.dataRows).map { document.rows[sheet.record(ofRow: $0)] }
            let selection = sheet.selectionRecords.filter { $0 >= sheet.headerOffset }.map { document.rows[$0] }
            return (table, selection, document.revision)
        }
        guard let first = snapshot() else { return }
        let titles = columnTitles
        // Defaults: what is selected as values, else the first column of numbers; the first other column as labels.
        let numeric = titles.indices.filter { isNumeric($0, in: first.table) }
        var values = sheet.selectedColumns.filter { numeric.contains($0) }.sorted()
        if values.isEmpty, let one = numeric.first { values = [one] }
        let label = titles.indices.first { !values.contains($0) && !numeric.contains($0) } ?? titles.indices.first { !values.contains($0) } ?? 0
        let setup = ChartData.Setup(kind: .column, label: label, values: values, series: nil, function: .sum, top: 0, order: .byLabel)
        let model = ChartModel(titles: titles, table: first.table, selection: first.selection, revision: first.revision, setup: setup,
                               reload: { snapshot() }, currentRevision: { [weak self] in self?.csvDocument?.revision })
        let base = (document.displayName as NSString).deletingPathExtension
        ChartTabController.show(model: model, name: "\(String(localized: "Diagramm")) – \(base)", next: window)
    }
}
