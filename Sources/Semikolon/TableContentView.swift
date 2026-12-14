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
import UniformTypeIdentifiers

/// A bar above the grid.
protocol TopBar: NSView {
    var height: CGFloat { get }
}

/// The inside of a document window: the bars that are open on top, the grid, the status line.
final class TableContentView: NSView {
    private let sheet: SheetView
    private let statusBar: StatusBar

    /// From the top down.
    private var bars: [any TopBar] = []

    func show(_ bar: any TopBar, atTop: Bool = false) {
        if bar.superview !== self {
            bars.insert(bar, at: atTop ? 0 : bars.count)
            addSubview(bar)
        }
        relayout()
    }

    func hide(_ bar: any TopBar) {
        bars.removeAll { $0 === bar }
        bar.removeFromSuperview()
        relayout()
    }

    func relayout() {
        needsLayout = true
        layoutSubtreeIfNeeded()
    }

    init(sheet: SheetView, statusBar: StatusBar) {
        self.sheet = sheet
        self.statusBar = statusBar
        super.init(frame: .zero)
        addSubview(sheet)
        addSubview(statusBar)
        registerForDraggedTypes([.fileURL])
    }

    // MARK: Files dragged onto the window

    private func tables(in info: any NSDraggingInfo) -> [URL] {
        let options: [NSPasteboard.ReadingOptionKey: Any] = [
            .urlReadingFileURLsOnly: true,
            .urlReadingContentsConformToTypes: [UTType.commaSeparatedText.identifier, UTType.tabSeparatedText.identifier,
                                                UTType.plainText.identifier],
        ]
        return info.draggingPasteboard.readObjects(forClasses: [NSURL.self], options: options) as? [URL] ?? []
    }

    override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        tables(in: sender).isEmpty ? [] : .copy
    }

    /// Each file opens in a tab of its own.
    override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        let urls = tables(in: sender)
        for url in urls {
            NSDocumentController.shared.openDocument(withContentsOf: url, display: true) { _, _, error in
                if let error { NSApp.presentError(error) }
            }
        }
        return !urls.isEmpty
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func layout() {
        super.layout()
        var above: CGFloat = 0
        for bar in bars {
            above += bar.height
            bar.frame = NSRect(x: 0, y: bounds.height - above, width: bounds.width, height: bar.height)
        }
        statusBar.frame = NSRect(x: 0, y: 0, width: bounds.width, height: StatusBar.height)
        sheet.frame = NSRect(x: 0, y: StatusBar.height, width: bounds.width, height: max(0, bounds.height - StatusBar.height - above))
    }

    override func resizeSubviews(withOldSize oldSize: NSSize) {
        super.resizeSubviews(withOldSize: oldSize)
        needsLayout = true
    }
}
