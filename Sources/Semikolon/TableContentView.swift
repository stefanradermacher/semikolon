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

/// The inside of a document window: an optional bar on top, the grid, the status line.
final class TableContentView: NSView {
    private let sheet: SheetView
    private let statusBar: StatusBar

    var topBar: SearchBar? {
        didSet {
            oldValue?.removeFromSuperview()
            if let topBar { addSubview(topBar) }
            needsLayout = true
            layoutSubtreeIfNeeded()
        }
    }

    init(sheet: SheetView, statusBar: StatusBar) {
        self.sheet = sheet
        self.statusBar = statusBar
        super.init(frame: .zero)
        addSubview(sheet)
        addSubview(statusBar)
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func layout() {
        super.layout()
        let bar = topBar?.height ?? 0
        topBar?.frame = NSRect(x: 0, y: bounds.height - bar, width: bounds.width, height: bar)
        statusBar.frame = NSRect(x: 0, y: 0, width: bounds.width, height: StatusBar.height)
        sheet.frame = NSRect(x: 0, y: StatusBar.height, width: bounds.width, height: max(0, bounds.height - StatusBar.height - bar))
    }

    override func resizeSubviews(withOldSize oldSize: NSSize) {
        super.resizeSubviews(withOldSize: oldSize)
        needsLayout = true
    }
}
